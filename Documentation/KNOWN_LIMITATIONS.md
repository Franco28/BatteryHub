# Limitaciones conocidas

- **Red local:** el código admite varias Macs, claves independientes, rotación de clave y sincronización cifrada del inventario. La lectura y sincronización aún deben validarse entre equipos en Wi-Fi real; la Mac debe estar despierta y ambas apps activas para actualizar el widget.
- **Widgets:** WidgetKit controla sus propios tiempos de recarga. No hay actualización en tiempo real garantizada. El widget de Mac conserva el snapshot remoto hasta 30 días sin sincronización.
- **Firma:** los grupos App Group iOS/macOS compilan en simulador, pero el Personal Team y el acceso firmado al contenedor no se validaron en equipos físicos.
- **Dispositivos:** no hay iPhone ni Watch físicos disponibles en este entorno. WatchConnectivity, widgets instalados, modo avión, suspensión/reactivación y reinstalación necesitan prueba física.
- **Historial:** se guarda localmente, con retención de hasta 30 días. El historial solo crece cuando se reciben lecturas; no crea datos mientras la app está suspendida.
- **Alertas:** se evalúan cuando BatteryHub recibe una lectura; iOS no garantiza ejecución periódica en segundo plano.
- **AirPods Pro:** no hay integración. Apple no documenta una API pública que garantice el nivel por auricular y estuche; no se inspeccionan APIs privadas ni protocolos propietarios.
- **Inicio de sesión Mac:** usa `SMAppService`; falta probar aprobación en una app firmada y autorización en System Settings.
- **Consumo y localización:** no se midió con Instruments; hay recursos `es-AR` y `en`, aún requieren revisión completa de textos e interpolaciones.
