# Seguridad y privacidad

BatteryHub no contiene telemetría, servidores externos ni credenciales de Apple. Las lecturas se guardan localmente en Application Support y en el App Group requerido para el widget. La lista del iPhone está versionada y se puede recuperar desde una copia previa; el historial tiene retención limitada.

WatchConnectivity entrega el último contexto y Apple puede diferirlo. No se solicita una tarea persistente para mantenerlo activo.

La red Mac–iPhone solo se anuncia cuando la persona activa **Compartir en la red local**. El UUID en TXT Bonjour identifica la instalación de Mac y no es secreto. La clave de 256 bits se copia manualmente y se guarda en Keychain. AES-GCM autentica y cifra solicitudes y respuestas; el servidor comprueba identidad, secuencia por cliente, nonces, tamaño y cantidad de dispositivos, y limita conexiones simultáneas. No se entregan datos ante claves incorrectas.

Cada Mac tiene una clave separada. Rotar la clave en macOS invalida las copias previas de todos los iPhone para esa Mac. Eliminar la Mac desde el iPhone borra solo la clave local; la revocación de cualquier copia anterior requiere rotar la clave en el Mac.

El inventario transferido se guarda en el App Group de macOS para el widget y vence tras 30 días sin sincronización. No se envía por Internet. La validación del canal en equipos físicos y de los perfiles Personal Team/App Group todavía está pendiente.

No se solicitan permisos de Bluetooth, Keychain Sharing, APNs ni background modes. Las notificaciones locales son opcionales; `SMAppService` respeta la aprobación que pide macOS.
