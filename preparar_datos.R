# =============================================================================
# Preparación de datos — Proyecto final: consumo, ingreso y remesas en México
# Genera un solo archivo: datos/base_consumo_ingreso.xlsx (hoja "datos" y hoja "notas")
# El R Markdown del proyecto solo lee ese Excel.
#
# Archivos de entrada (carpeta datos/):
#   fred_NCPRSAXDCMXQ.csv  Consumo privado real, a.e. (millones de pesos de 2018)
#   fred_NCPSAXDCMXQ.csv   Consumo privado nominal, a.e. (millones de pesos corrientes)
#   fred_NGDPRSAXDCMXQ.csv PIB real, a.e. (millones de pesos de 2018)
#   fred_EXMXUS.csv        Tipo de cambio pesos por dólar, promedio mensual
#   fred_CPIAUCSL.csv      CPI de EE.UU., mensual (para las remesas en dólares de 2018)
#   (los CSV de FRED se descargan automáticamente si no están en datos/)
#   BD_Cuentas_institucionales_de_la_economia.xlsx   INEGI, CSI trimestrales (2008T1-)
#   Consulta_20261206-165153450.xlsx                 Banxico SIE, remesas (SE27803)
# =============================================================================

library(readxl)
library(dplyr)
library(zoo)
library(seasonal)
library(writexl)

dir_datos <- "datos"
archivo_inegi   <- file.path(dir_datos, "BD_Cuentas_institucionales_de_la_economia.xlsx")
archivo_banxico <- file.path(dir_datos, "Consulta_20261206-165153450.xlsx")
archivo_salida  <- file.path(dir_datos, "base_consumo_ingreso.xlsx")
actualizar_fred <- FALSE

# --- FRED ---------------------------------------------------------------------
leer_fred <- function(id) {
  archivo <- file.path(dir_datos, paste0("fred_", id, ".csv"))
  if (!file.exists(archivo) || actualizar_fred)
    download.file(paste0("https://fred.stlouisfed.org/graph/fredgraph.csv?id=", id),
                  archivo, quiet = TRUE)
  d <- read.csv(archivo, na.strings = c(".", ""))
  na.omit(data.frame(fecha = as.Date(d[[1]]), valor = as.numeric(d[[2]])))
}
trimestral <- function(d, nombre) {
  setNames(data.frame(as.yearqtr(d$fecha), d$valor), c("trimestre", nombre))
}

c_real   <- trimestral(leer_fred("NCPRSAXDCMXQ"), "c_real")
c_nom    <- trimestral(leer_fred("NCPSAXDCMXQ"),  "c_nom")
pib_real <- trimestral(leer_fred("NGDPRSAXDCMXQ"), "pib_real")
tc_mens  <- leer_fred("EXMXUS")
cpi_us   <- leer_fred("CPIAUCSL") %>%                 # CPI de EE.UU., mensual
  mutate(trimestre = as.yearqtr(fecha)) %>%
  group_by(trimestre) %>% summarise(cpi_us = mean(valor), .groups = "drop")
cpi_us$cpi_us <- 100 * cpi_us$cpi_us /                 # base 2018 = 100
  mean(cpi_us$cpi_us[floor(as.numeric(cpi_us$trimestre)) == 2018])

# --- INEGI: ingreso disponible bruto (B.6b), Cuenta de Distribución Secundaria ---
inegi <- suppressMessages(read_excel(archivo_inegi, col_names = FALSE))
fila_inegi <- function(cuenta, codigo, sector) {
  i <- which(inegi[[2]] == cuenta & inegi[[3]] == codigo &
             substr(inegi[[5]], 1, 3) == "U/A" & inegi[[6]] == sector)
  if (length(i) != 1) stop("No se encontró una fila única para ", codigo, " ", sector)
  as.numeric(unlist(inegi[i, 8:ncol(inegi)]))
}
# Encabezados: renglón 5 = año (solo en el primer trimestre), renglón 6 = trimestre romano
anios <- na.locf(as.numeric(unlist(inegi[5, 8:ncol(inegi)])))
trims <- match(unlist(inegi[6, 8:ncol(inegi)]), c("I", "II", "III", "IV"))
fechas_inegi <- as.yearqtr(anios + (trims - 1) / 4)

cta <- "Cuenta de Distribución Secundaria del Ingreso"
yd <- data.frame(trimestre   = fechas_inegi,
                 yd_hog_nom  = fila_inegi(cta, "B.6b", "S.14"),
                 yd_isfl_nom = fila_inegi(cta, "B.6b", "S.15")) %>%
  filter(!is.na(yd_hog_nom)) %>%
  # Hogares + ISFLSH: misma cobertura que el consumo privado de las cuentas nacionales
  mutate(yd_nom = yd_hog_nom + yd_isfl_nom)

# --- Banxico: remesas familiares (millones de dólares, mensual) ------------------
bx <- suppressMessages(read_excel(archivo_banxico, col_names = FALSE))
fila_enc <- which(bx[[2]] == "SE27803")
stopifnot(length(fila_enc) == 1)
rem_mens <- bx[(fila_enc + 1):nrow(bx), 1:2]
rem_mens <- na.omit(data.frame(
  fecha   = as.Date(as.numeric(rem_mens[[1]]), origin = "1899-12-30"),  # fecha serial de Excel
  rem_usd = as.numeric(rem_mens[[2]])))

# A pesos con el tipo de cambio del mismo mes; luego suma trimestral.
# Solo trimestres completos (3 meses).
rem <- rem_mens %>%
  inner_join(rename(tc_mens, tc = valor), by = "fecha") %>%
  mutate(trimestre = as.yearqtr(fecha), rem_mxn_nom = rem_usd * tc) %>%
  group_by(trimestre) %>%
  summarise(meses = n(), rem_usd = sum(rem_usd), tc = mean(tc),
            rem_mxn_nom = sum(rem_mxn_nom), .groups = "drop") %>%
  filter(meses == 3) %>% select(-meses)

# --- Unir, deflactar y desestacionalizar ----------------------------------------
base <- c_real %>%
  full_join(c_nom, by = "trimestre") %>%
  full_join(pib_real, by = "trimestre") %>%
  full_join(yd, by = "trimestre") %>%
  full_join(rem, by = "trimestre") %>%
  left_join(cpi_us, by = "trimestre") %>%
  filter(!is.na(trimestre)) %>%
  arrange(trimestre) %>%
  mutate(deflactor_c = 100 * c_nom / c_real,          # deflactor implícito del consumo
         yd_real_nsa  = 100 * yd_nom / deflactor_c,
         rem_real_nsa = 100 * rem_mxn_nom / deflactor_c,
         rem_usd_real_nsa = 100 * rem_usd / cpi_us)      # dólares de 2018

# X-13ARIMA-SEATS sobre el tramo sin faltantes de cada serie
desestacionalizar <- function(x, fechas) {
  ok <- !is.na(x)
  y  <- ts(x[ok], start = c(floor(as.numeric(fechas[ok][1])), cycle(fechas[ok][1])),
           frequency = 4)
  out <- rep(NA_real_, length(x))
  out[ok] <- as.numeric(final(seas(y)))
  out
}
base$yd_real  <- desestacionalizar(base$yd_real_nsa,  base$trimestre)
base$rem_real <- desestacionalizar(base$rem_real_nsa, base$trimestre)
base$rem_usd_real <- desestacionalizar(base$rem_usd_real_nsa, base$trimestre)

salida <- base %>%
  mutate(trimestre = format(trimestre, "%Y-T%q")) %>%
  select(trimestre, c_real, pib_real, yd_real, rem_real,
         c_nom, deflactor_c, yd_nom, yd_hog_nom, yd_isfl_nom, yd_real_nsa,
         rem_usd, tc, rem_mxn_nom, rem_real_nsa,
         cpi_us, rem_usd_real_nsa, rem_usd_real)

notas <- data.frame(
  variable = names(salida),
  descripcion = c(
    "Trimestre (AAAA-Tq)",
    "Consumo privado, millones de pesos de 2018, a.e. (INEGI vía FMI-IFS, FRED NCPRSAXDCMXQ)",
    "PIB, millones de pesos de 2018, a.e. (INEGI vía FMI-IFS, FRED NGDPRSAXDCMXQ)",
    "Ingreso disponible bruto Hogares+ISFLSH, millones de pesos de 2018, a.e. (X-13)",
    "Remesas familiares, millones de pesos de 2018, a.e. (X-13)",
    "Consumo privado, millones de pesos corrientes, a.e. (FRED NCPSAXDCMXQ)",
    "Deflactor implícito del consumo privado = 100 * c_nom / c_real",
    "Ingreso disponible bruto Hogares (S.14) + ISFLSH (S.15), B.6b, millones de pesos corrientes, sin a.e. (INEGI CSIT)",
    "Ingreso disponible bruto Hogares (S.14), millones de pesos corrientes (INEGI CSIT)",
    "Ingreso disponible bruto ISFLSH (S.15), millones de pesos corrientes (INEGI CSIT)",
    "yd_nom deflactado, sin ajuste estacional",
    "Remesas familiares, millones de dólares, suma trimestral (Banxico SIE SE27803)",
    "Tipo de cambio pesos por dólar, promedio trimestral de los promedios mensuales (FRED EXMXUS)",
    "Remesas en millones de pesos corrientes: suma trimestral de remesas mensuales x tipo de cambio mensual",
    "rem_mxn_nom deflactado, sin ajuste estacional",
    "CPI de EE.UU., promedio trimestral, 2018 = 100 (FRED CPIAUCSL)",
    "Remesas en millones de dólares de 2018 (rem_usd / cpi_us), sin ajuste estacional",
    "Remesas en millones de dólares de 2018, a.e. (X-13)"))

write_xlsx(list(datos = salida, notas = notas), archivo_salida)
cat("Guardado:", archivo_salida, "\n")
print(sapply(salida[-1], function(x) {
  r <- range(which(!is.na(x))); paste(salida$trimestre[r[1]], "a", salida$trimestre[r[2]])
}))
