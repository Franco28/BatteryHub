# Arquitectura

## Targets y datos

El proyecto Xcode contiene las apps de iOS, watchOS y macOS y sus tres extensiones WidgetKit. `Shared/BatteryDevice.swift` define el modelo común y valida porcentajes, identidad y origen al decodificar. Las fuentes concretas de batería quedan dentro de cada target de plataforma.

`BatteryStore` mantiene la lista del iPhone como archivo JSON versionado en Application Support. Admite el formato anterior, conserva una copia previa y rescata registros válidos de archivos parcialmente dañados. `BatteryHistoryStore` guarda localmente hasta 30 días de muestras recibidas, deduplica lecturas iguales muy cercanas y limita el total almacenado.

Los targets de cada plataforma escriben snapshots en su App Group para el widget. El Mac mezcla su lectura local con el último inventario recibido del iPhone; elimina la copia remota tras 30 días sin sincronización. Widgets y gráficos muestran muestras con su fecha y no generan lecturas si la plataforma no entregó datos.

## Flujo por plataforma

- **iOS:** `PhoneBatteryMonitor` consulta `UIDevice`; `PhoneModel` coordina persistencia, alertas, el bridge WatchConnectivity y el cliente Bonjour. Sincroniza el inventario al emparejar, al recibir lecturas con la app activa y a pedido.
- **watchOS:** `WatchBatteryModel` consulta `WKInterfaceDevice`, combina el último contexto recibido del iPhone, guarda el historial local y permite solicitar una actualización inmediata cuando el counterpart es alcanzable.
- **macOS:** `MacBatteryMonitor` observa `IOPowerSources`, mantiene el historial local y publica una identidad UUID no secreta por TXT Bonjour. `MacBatteryService` escucha solo cuando la persona activa compartir, recibe lecturas o snapshots autenticados, y publica estos últimos para el widget.

WatchConnectivity puede diferir entregas; WidgetKit decide el momento efectivo de recarga. Ninguno de los dos se presenta como transmisión continua.

## Red local y claves

Cada Mac anuncia su UUID estable para distinguir equipos con nombres iguales. Las claves de pareo son independientes por Mac, se guardan en Keychain y se copian manualmente. Las peticiones AES-GCM incluyen UUID de cliente, nonce, identificador de solicitud y secuencia monotónica persistida por cliente. La Mac limita conexiones y tamaño de frame, valida snapshots y acepta las operaciones `readBattery` y `syncDevices`.

Rotar la clave de una Mac invalida todas las copias anteriores para ese equipo. Eliminar el registro en el iPhone elimina su clave local, pero la revocación de copias requiere rotar en la Mac. Wi-Fi real y perfiles App Group firmados aún requieren pruebas físicas.

## Decisiones

- API públicas de Apple, Swift 6, SwiftUI y concurrencia estructurada.
- Sin servicios externos, telemetría, sondeo continuo ni muestras sintéticas.
- Porcentaje `nil` para lectura ausente; `0` solo para una lectura real.
- Persistencia pequeña con recuperación local en vez de sincronización en la nube.
