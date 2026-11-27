# Protocolo de red local

## Estado

La Mac publica `_batteryhub._tcp` solo cuando se activa el control de compartir. El iPhone descubre endpoints con `NWBrowser`. El intercambio usa TCP con un JSON por línea, limitado a 64 KiB, y timeout de ocho segundos.

Cada línea contiene un sobre con versión 1 y bytes combinados de `AES.GCM`. La clave es de 32 bytes aleatorios, mostrada en la Mac para transferencia manual y guardada por cada app en Keychain. AAD fija la etiqueta `BatteryHub protocol v1`. La petición incluye `requestID`, nonce UUID, secuencia monotónica y operación `readBattery`; la respuesta replica el request ID y nonce y adjunta una `BatteryDevice`. El iPhone valida ambos identificadores antes de guardar.

La Mac solo responde si puede autenticar el sobre, la operación coincide, el nonce no está en su ventana reciente y la secuencia supera la última aceptada guardada en Keychain. Errores, frames malformados, clave incorrecta y repetición cierran la conexión sin devolver una lectura.

## Alcance y pendientes de validación

El protocolo actual está limitado a un pareo personal y una lectura por conexión. Falta implementar interfaz de revocación/rotación de clave y comprobar reintentos/redes domésticas con aislamiento de clientes. No debe ampliarse a más pares sin identidad y secuencias separadas por par.

Cada solicitud y respuesta viaja como JSON cifrado en un frame delimitado por LF. El receptor acumula lecturas parciales de TCP hasta completar un solo frame, rechaza bytes extra y aplica un máximo de 65.536 bytes. La Mac en suspensión no puede garantizar lecturas actuales. El iPhone y el Watch deben conservar una lectura anterior con su fecha y marcarla como desactualizada.
