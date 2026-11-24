# PCScanner

Relevamiento de hardware para el servicio técnico de Tec.Nito. El cliente ejecuta un archivo `.bat` en su computadora y el técnico recibe un resumen del equipo listo para diagnosticar o presupuestar.

![Reporte de ejemplo, con datos inventados](docs/reporte-ejemplo.png)

## Cómo funciona

1. `TecNito Datos.bat` es un script híbrido: arranca como `.bat`, pide permisos de administrador y ejecuta su parte en PowerShell.
2. Con CIM/WMI lee el sistema operativo, la batería, la marca y el modelo, el procesador, la placa base y su BIOS, los módulos de memoria y los slots libres, los discos y sus particiones, la placa de video y las temperaturas disponibles.
3. Abre la página del reporte con esos datos en la dirección, y la página completa el formulario.
4. El cliente agrega los síntomas que nota y envía el reporte por WhatsApp con un botón.

Si alguien abre la página sin el script, muestra solo lo que el navegador puede detectar y ofrece descargar el `.bat`.

## Uso

Página del reporte: https://nicosgandurra.github.io/PCScanner-TecNito/

Descargar `TecNito Datos.bat`, hacer doble clic y aceptar el pedido de permisos.

## Límites

- Funciona en Windows.
- Algunos datos dependen del fabricante: la temperatura del procesador solo aparece si la BIOS la expone, y la de la placa de video solo en placas NVIDIA con `nvidia-smi`.
- Los datos viajan en la dirección de la página, que es estática y no los guarda. Solo salen del equipo si el cliente toca el botón de WhatsApp.

## Hecho con

PowerShell, Batch, HTML, CSS y JavaScript.
