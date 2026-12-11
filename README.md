# Consumo, ingreso disponible y remesas en México: una relación de equilibrio de largo plazo

Proyecto final del curso **Series de Tiempo** (Facultad de Economía, UNAM, semestre 2027-I;
[repositorio del curso](https://github.com/benjov/Series-Tiempo-2026)).

**Autores:** Rodríguez Gutiérrez Andrea Monserrat, Sánchez Solís Bruno y Vázquez Nicolás José Manuel.

Se replica para México el análisis de cointegración entre consumo e ingreso de Paccagnini
(2026, *Macroeconometrics*) y se amplía con las remesas: pruebas de raíz unitaria, Johansen,
Engle–Granger y Gregory–Hansen, un VECM con pruebas sobre β y α, respuestas a impulso,
descomposición de varianza y pruebas de robustez.

- **Documento:** [`trabajo_final.pdf`](trabajo_final.pdf)
- **Cálculos (R Markdown renderizado):** [ver en el navegador](https://br0san.github.io/consumo-remesas-mexico/Proyecto_Cointegracion_Consumo_Ingreso.html)
  (archivo: [`Proyecto_Cointegracion_Consumo_Ingreso.html`](Proyecto_Cointegracion_Consumo_Ingreso.html))

## Resultados principales

Especificación principal: consumo, ingreso disponible y remesas (2008T1–2026T1, T = 73, VAR con
2 rezagos y tendencia restringida a la relación de largo plazo).

| Prueba | Resultado |
|---|---|
| Rango de cointegración (traza; con corrección de Reinsel–Ahn) | r = 1 |
| Vector de cointegración | ln C = 0.750 ln YD − 0.085 ln Rem + 0.002 t |
| H2: elasticidad unitaria respecto a YD | p = 0.29 (no se rechaza) |
| H3: las remesas no entran al largo plazo (β_Rem = 0) | p = 0.009 (se rechaza) |
| Ajuste del consumo, α_C | −0.264 (p = 0.006) |
| H4: exogeneidad débil conjunta de YD y Rem | p = 0.73 (no se rechaza) |
| Consumo y PIB (1993–2026) | no hay cointegración |

## Estructura del repositorio

```
Proyecto_Cointegracion_Consumo_Ingreso.Rmd   Análisis completo: lee datos/, escribe figuras/ y tablas/
Proyecto_Cointegracion_Consumo_Ingreso.html  Versión renderizada del R Markdown
preparar_datos.R                             Construye datos/base_consumo_ingreso.xlsx desde las fuentes
trabajo_final.tex                            Documento (lee figuras/, tablas/ y referencias.bib)
trabajo_final.pdf                            Documento compilado
referencias.bib                              Bibliografía
datos/base_consumo_ingreso.xlsx              Base trimestral (hoja "datos") y descripción de columnas (hoja "notas")
figuras/  tablas/                            Figuras (PDF) y cuadros (LaTeX) generados por el R Markdown
```

## Cómo reproducir

Desde la raíz del repositorio:

1. Correr el R Markdown (en RStudio, *Knit*; o en la consola):
   ```r
   rmarkdown::render("Proyecto_Cointegracion_Consumo_Ingreso.Rmd")
   ```
   Regenera el HTML, `figuras/` y `tablas/`. El *bootstrap* de las respuestas a impulso usa
   una semilla fija, así que los cuadros salen idénticos en cada corrida.
2. Compilar el documento:
   ```sh
   latexmk -pdf trabajo_final.tex
   ```

## Datos y fuentes

El análisis usa la base ya construida `datos/base_consumo_ingreso.xlsx`, por lo que corre sin
conexión. Para reconstruirla desde las fuentes, se cambia `descargar <- TRUE` en el R Markdown;
eso ejecuta `preparar_datos.R`, que necesita estos archivos en `datos/` (no incluidos en el
repositorio):

| Archivo | Fuente |
|---|---|
| `fred_NCPRSAXDCMXQ.csv`, `fred_NCPSAXDCMXQ.csv`, `fred_NGDPRSAXDCMXQ.csv`, `fred_EXMXUS.csv`, `fred_CPIAUCSL.csv` | [FRED](https://fred.stlouisfed.org/series/NCPRSAXDCMXQ): consumo real y nominal, PIB, tipo de cambio y CPI de EE. UU. El script los descarga solo si faltan. |
| `BD_Cuentas_institucionales_de_la_economia.xlsx` | INEGI, Cuentas por Sectores Institucionales Trimestrales (ingreso disponible bruto B.6b, S.14 y S.15). |
| `Consulta_20261206-165153450.xlsx` | [Banxico, SIE](https://www.banxico.org.mx/SieInternet/), serie `SE27803` (remesas familiares, mensual). |

## Software

- R ≥ 4.4 (probado con 4.6.1):
  ```r
  install.packages(c("urca", "vars", "readxl", "dplyr", "tidyr", "ggplot2", "zoo",
                     "knitr", "rmarkdown", "tibble",
                     "seasonal", "writexl"))   # las dos últimas, solo para preparar_datos.R
  ```
- Una distribución de LaTeX con `pdflatex`, `bibtex` y `latexmk` (MiKTeX o TeX Live).

## Estado

- Verificado: un clon limpio de este repositorio regenera con el R Markdown todos los cuadros
  de `tablas/`, idénticos byte a byte a los incluidos, y compila `trabajo_final.pdf` sin errores.
- La reconstrucción de la base desde las fuentes (`descargar <- TRUE`) no se verificó en este
  repositorio, porque los archivos originales de INEGI y Banxico no están incluidos.
