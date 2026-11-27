# Instalación

## Requisitos

- Mac con Xcode 27.2 y macOS Tahoe 26.6 o posterior.
- Cuenta Apple agregada en Xcode y Personal Team visible en Signing & Capabilities.
- iPhone y Apple Watch para probar lectura y WatchConnectivity reales. No se detectaron dispositivos físicos en la inspección inicial.

## En Xcode

1. Abrí `BatteryHub.xcodeproj`.
2. Para **solo Watch**, elegí tu Personal Team en Signing & Capabilities de `BatteryHub Watch App` y `BatteryHub Watch Widget`.
3. Seleccioná el scheme `BatteryHub Watch App`, elegí el Apple Watch emparejado como destino y presioná **Run**. No hace falta instalar ni firmar el target iOS para esta modalidad. El target Watch declara `WKRunsIndependentlyOfCompanionApp = YES`; conserva el bundle ID companion para las funciones opcionales de WatchConnectivity.
4. Si también vas a instalar iOS o macOS, seleccioná tu Personal Team en sus targets de app y widget. Si Xcode informa que un identificador ya está ocupado, personalizá los bundle IDs manteniendo el Watch vinculado como `<bundle iOS>.watchkitapp`.
5. Para instalar también la app de iPhone, elegí el scheme `BatteryHub` y el iPhone como destino. Abrí las dos apps para que WatchConnectivity intercambie contexto.
6. Para macOS, ejecutá el scheme `BatteryHub macOS`; la app aparece como elemento de barra de menú.
7. En cada Mac que quieras agregar, abrí el menú BatteryHub, activá **Compartir en la red local** y copiá su clave de pareo. Cada Mac conserva una identidad y clave independientes.
8. En el iPhone, autorizá la red local cuando iOS lo solicite, pegá la clave de esa Mac y tocá **Emparejar y leer**. Luego de validar la primera lectura, la clave queda guardada en Keychain separada por Mac.
9. Tras emparejar, el iPhone envía el inventario cifrado a esa Mac. También podés actualizarlo con **Sincronizar dispositivos con esta Mac**; mientras BatteryHub está activa, las nuevas lecturas vuelven a sincronizarse.

Para rotar una clave, elegí **Cambiar clave de pareo…** en el menú de esa Mac y confirmá. Esto invalida las claves guardadas en todos los iPhone para esa Mac; cada uno debe emparejarse de nuevo. Eliminar una Mac desde la lista del iPhone solo borra la clave local; rotá la clave en macOS para revocar copias anteriores.

Con el iPhone conectado y el Personal Team seleccionado, la instalación de iOS también puede hacerse con `./scripts/install-iphone.sh <UDID>`. Para instalar solo watchOS, seleccioná el scheme `BatteryHub Watch App`, elegí el Watch como destino y ejecutá desde Xcode; no ejecutes el scheme iOS. El Apple Watch debe permanecer emparejado con un iPhone para la configuración normal del reloj, pero la app BatteryHub de iPhone es opcional.

Sin BatteryHub en el iPhone, el Watch puede leer su batería y usar su widget local. No recibirá el inventario del iPhone ni podrá intercambiar lecturas con esa app por WatchConnectivity.

No se necesita Internet para leer la batería local o intercambiar datos entre dispositivos de la misma red local una vez instaladas las apps. La Mac debe estar despierta y compartir habilitado para una lectura actual.

## Smart Stack y complicaciones

1. Instalá BatteryHub en el Apple Watch desde Xcode. Puede instalarse de forma independiente de la app iOS.
2. Abrí la app del Watch al menos una vez para escribir las lecturas en el contenedor compartido.
3. Agregá BatteryHub a Smart Stack o a una esfera que acepte complicaciones.
4. Si el sistema ofrece configuración, elegí un dispositivo; sin selección muestra hasta tres.

Los formatos incluidos son circular, rectangular e inline. Los datos se refrescan cuando cambia el contexto del Watch y según el presupuesto de WidgetKit; no son en tiempo real. Apple documenta que los App Groups de watchOS no dependen de membresía paga, pero el perfil con el Personal Team debe confirmarse al firmar e instalar en un reloj real.

## Widgets de iPhone y Mac

1. Firmá y ejecutá `BatteryHub` en el iPhone o `BatteryHub macOS` en la Mac con su extensión embebida.
2. Abrí la app al menos una vez para que escriba el snapshot en su App Group.
3. En iPhone, mantené presionada la pantalla de inicio, agregá BatteryHub y elegí tamaño y dispositivo. En Mac, abrí la galería de widgets desde el escritorio o el Centro de notificaciones y agregá BatteryHub.

El widget de iPhone puede mostrar los dispositivos guardados por BatteryHub en ese iPhone. El widget de Mac muestra su batería y el último inventario sincronizado desde el iPhone; esa copia remota se elimina luego de 30 días sin sincronización. El contenido se actualiza al guardar una lectura y mediante el timeline; WidgetKit decide el momento efectivo de refresco.

Los grupos iOS/macOS están configurados en los targets y el build de simulador los incluye. Sus perfiles Personal Team y el acceso firmado al contenedor no se validaron en dispositivos físicos; Apple exige que la app y su extensión compartan el grupo y que el perfil autorice el entitlement.
