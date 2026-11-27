# Limitaciones conocidas

- **Red local:** existe Bonjour y un canal AES-GCM con pareo manual; falta probarlo en Wi-Fi real, probar rechazo de clientes no pareados en hardware y añadir una interfaz de rotación/revocación de clave. La Mac debe estar despierta.
- **AirPods Pro:** no hay integración. CoreBluetooth permite consultar servicios GATT expuestos por un periférico, pero Apple no documenta una API pública de AirPods que garantice nivel separado de los auriculares y estuche ni su estado de carga. No se inspeccionan APIs privadas ni protocolos propietarios.
- **Widgets/complicaciones:** hay targets WidgetKit para Watch, iPhone y Mac, con configuración de dispositivo y timeline. El Mac solo aporta su propia lectura; no recibe aún el inventario del iPhone. Los perfiles App Group iOS/macOS y el widget visible en cada dispositivo requieren validación firmada. WidgetKit no promete actualización continua.
- **Personal Team:** la firma no fue realizada en este entorno. La instalación gratuita requiere renovar perfiles cada siete días según la documentación vigente de Apple.
- **Dispositivos:** no hay iPhone/Watch físicos conectados. El Mac anfitrión es un MacBook Pro M5 Pro; la app arrancó allí, pero no se verificó la lectura mostrada en su menú. WatchConnectivity, suspensión/reactivación y reinstalación requieren pruebas adicionales.
- **Alertas:** se evalúan solo cuando la app recibe una lectura; iOS no garantiza ejecución periódica de fondo.
- **Inicio de sesión Mac:** la opción existe con SMAppService, pero requiere probar la aprobación en una app firmada y autorización en System Settings.
- **Consumo:** no se midió con Instruments. No hay sondeo continuo de red ni tareas persistentes.
- **Localización:** hay recursos básicos `es-AR` y `en`; aún falta revisar todas las cadenas e interpolaciones con hablantes nativos.
