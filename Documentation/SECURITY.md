# Seguridad

BatteryHub no contiene telemetría, servidores externos ni credenciales de Apple. Las lecturas de iPhone se guardan en el sandbox de la app en `Application Support/BatteryHub/devices.json`; el sistema protege ese contenedor conforme al nivel de protección de datos disponible.

La transferencia iPhone-Watch usa WatchConnectivity administrado por Apple. `updateApplicationContext` representa el estado más reciente y puede demorarse; no promete comunicación inmediata.

La conexión Mac-iPhone usa una clave aleatoria de 256 bits almacenada en Keychain en ambos dispositivos. La clave se copia manualmente durante el pareo, no se transmite por la red. AES-GCM autentica y cifra las solicitudes/respuestas. El protocolo incluye versión, identificadores, nonce y secuencia; la Mac persiste la secuencia aceptada y mantiene una ventana acotada de nonces. El servidor limita el tamaño del frame y cierra conexiones incompletas tras ocho segundos. Los mensajes con clave incorrecta o repetidos no reciben datos de batería.

El nombre y los metadatos Bonjour son visibles para la red local cuando la persona activa el servicio. Los datos de batería solo se entregan tras autenticar la clave. No se completó una auditoría de penetración ni una prueba con clientes reales en Wi-Fi; la implementación aún requiere esa validación.

No se solicitan permisos de Bluetooth, no se usa Keychain Sharing, APNs ni background modes. Hay un App Group por plataforma para compartir snapshots entre cada app y su extensión de widget. El grupo watchOS no depende de membresía paga según Apple; la firma Personal Team de los grupos iOS/macOS y el acceso efectivo de todas las extensiones aún requieren validación en equipos firmados. Las notificaciones locales son opcionales y piden permiso solo si el usuario las activa. El inicio de sesión Mac usa `SMAppService`, con autorización de macOS. No instalar LaunchAgents ni automatizaciones de renovación en esta versión.
