# Arquitectura

## Targets y flujo

El proyecto Xcode contiene `BatteryHub` (iOS), `BatteryHub iOS Widget`, `BatteryHub Watch App`, `BatteryHub Watch Widget`, `BatteryHub macOS` y `BatteryHub macOS Widget`. `Shared/BatteryDevice.swift` define el modelo Codable con estado de batería, disponibilidad, origen y marcas de tiempo. `Shared/BatteryWidgetSnapshotStore.swift` publica snapshots locales al grupo de cada plataforma; `BatteryHub Widget Shared/BatteryWidgets.swift` comparte la UI y el proveedor de timeline entre las tres extensiones. Las fuentes de batería permanecen dentro de cada app target.

En iOS, `PhoneBatteryMonitor` consulta `UIDevice`; `BatteryStore` conserva un JSON pequeño en Application Support; `MacDiscovery` busca el servicio Bonjour de la Mac y `MacBatteryClient` solicita una lectura cifrada; `PhoneWatchBridge` publica el estado mediante `WCSession.updateApplicationContext` y acepta la última lectura local del Watch. WatchConnectivity es oportunista, por lo que ambos dispositivos conservan su snapshot aunque la entrega se demore.

En watchOS, `WatchBatteryModel` lee la batería del reloj con `WKInterfaceDevice`, combina esas lecturas locales con el último contexto del iPhone y permite ordenar dispositivos. El botón de actualización solicita una lectura inmediata al iPhone cuando el counterpart está disponible; si no, conserva el último contexto recibido. En macOS, `MacBatteryMonitor` lee `IOPowerSources` desde IOKit al inicio, ante notificaciones del sistema y a pedido; la UI aparece en `MenuBarExtra`. `MacBatteryService` publica Bonjour únicamente cuando la persona activa Compartir; atiende solicitudes pequeñas con timeout y contesta solo si AES-GCM autentica la clave de pareo. La opción de inicio de sesión usa `SMAppService.mainApp` y requiere aprobación del usuario en macOS.

En iOS, `BatteryAlerts` permite configurar un umbral por dispositivo y solicita permiso al habilitar notificaciones locales. Deduplica alertas de batería baja/crítica y carga completa. Las alertas se evalúan al recibir una lectura; no implican ejecución continua en segundo plano.

El Watch, iPhone y Mac escriben un snapshot JSON en el App Group de su plataforma. Los widgets de Watch e iPhone leen la lista que conoce cada app; el Mac actualmente conoce su propia batería y su widget muestra esa lectura local. Cada widget permite seleccionar un dispositivo mediante App Intents o mostrar varios. La app pide nuevos timelines al cambiar el snapshot; WidgetKit conserva el control sobre cuándo se muestran.

## Fronteras actuales

El protocolo local está implementado con AES-GCM y datos autenticados. El código de pareo es secreto aleatorio de 256 bits y se transfiere manualmente fuera de banda; `BatteryWire` cifra la petición y la respuesta. `BatteryFrameBuffer` reconstruye frames delimitados por LF sin asumir que un `receive` de TCP equivale a un mensaje y aplica un límite de tamaño. El servidor conserva la última secuencia en Keychain y una ventana de nonces recientes para rechazar repetición. La configuración local no se probó todavía sobre una red Wi-Fi física.

Los App Groups están asignados a cada app y extensión de widgets; el grupo watchOS existente permanece separado. Apple documenta que el grupo watchOS no depende de membresía paga y que las extensiones de widget comparten datos con su app por un contenedor de grupo. La firma de los grupos iOS/macOS se compila en simulador, pero el perfil Personal Team y el acceso efectivo al contenedor deben comprobarse al ejecutar en equipos firmados.

## Decisiones

- Persistencia JSON atómica, suficiente para la lista pequeña de un usuario.
- El porcentaje es opcional y se valida en 0...100.
- La ausencia de soporte se distingue de desconexión y de una lectura antigua.
- No se mantiene una tarea de red en segundo plano ni se solicita impedir la suspensión.
- Swift Package Manager expone el modelo para las pruebas; el proyecto Xcode compila directamente la carpeta `Shared` en cada aplicación.
