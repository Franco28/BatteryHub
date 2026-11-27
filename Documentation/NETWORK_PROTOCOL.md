# Protocolo de red local

## Descubrimiento e identidad

La Mac publica `_batteryhub._tcp` solo mientras **Compartir en la red local** está activado. Cada instalación de macOS conserva un UUID aleatorio en `UserDefaults` y lo anuncia como `device-id` en el TXT de Bonjour. El UUID identifica la Mac en la red, no es una credencial. El iPhone usa ese identificador para distinguir equipos con nombres iguales y guardar una clave por Mac.

## Mensajes y protección

El intercambio usa TCP, un JSON por línea, un máximo de 65.536 bytes, ocho conexiones simultáneas y un timeout de ocho segundos. Cada sobre lleva versión 1 y bytes combinados de `AES.GCM`, con AAD `BatteryHub protocol v1`. La clave aleatoria de 256 bits se copia manualmente desde la Mac y se guarda en Keychain. El servidor se cierra ante clave incorrecta, frame inválido o repetición.

Cada petición incluye `requestID`, nonce UUID, secuencia monotónica, UUID del cliente y operación. La Mac persiste secuencias por cliente y limita nonces repetidos. Las respuestas autenticadas repiten `requestID` y nonce; el iPhone valida ambos y la identidad de la Mac antes de aceptar una lectura.

## Operaciones

- `readBattery`: devuelve la lectura local de la Mac.
- `syncDevices`: envía el inventario que conoce el iPhone, cifrado en el mismo protocolo. La Mac valida IDs y tipos, rechaza duplicados, limita la lista a 64 elementos y la guarda en su App Group para el widget.

El iPhone sincroniza al emparejar, al recibir lecturas mientras la app está activa, y ofrece un botón para sincronizar manualmente. La Mac elimina del widget la copia remota luego de 30 días sin sincronización. La Mac no obtiene datos del iPhone por otro canal.

## Claves y revocación

Cada Mac tiene su propia clave. En el menú de macOS se puede rotar; hacerlo invalida la clave en todos los iPhone que usaban esa Mac, que deberán emparejarse de nuevo. Eliminar una Mac desde el iPhone solo borra su clave local. Para revocar una copia antigua, hay que rotar la clave en la Mac.

## Límites de validación

El protocolo está implementado y tiene cobertura unitaria de cifrado, compatibilidad, validación de snapshots, secuencias, nonces y frames TCP. La red Wi-Fi física, Bonjour entre equipos, rotación con clientes reales y el acceso firmado a App Groups siguen pendientes de prueba en dispositivos. La Mac debe estar despierta; no hay sondeo continuo ni tarea de red persistente.
