# Instalación

## Requisitos

- Mac con Xcode 27.2 y macOS Tahoe 26.6 o posterior.
- Cuenta Apple agregada en Xcode y Personal Team visible en Signing & Capabilities.
- iPhone y Apple Watch para probar lectura y WatchConnectivity reales. No se detectaron dispositivos físicos en la inspección inicial.

## En Xcode

1. Abrí `BatteryHub.xcodeproj`.
2. Seleccioná el target `BatteryHub`, luego Signing & Capabilities y elegí tu Personal Team.
3. Repetí para `BatteryHub Watch App` y `BatteryHub macOS`. Si Xcode informa que un identificador ya está ocupado, personalizá los bundle identifiers manteniendo el identificador del companion Watch como `<bundle iOS>.watchkitapp`.
4. Elegí el iPhone conectado como destino y ejecutá BatteryHub. Xcode instalará el companion Watch si está emparejado y disponible.
5. Para macOS, ejecutá el scheme `BatteryHub macOS`; la app aparece como elemento de barra de menú.
6. Abrí BatteryHub en el iPhone y luego en el Watch para permitir que WatchConnectivity intercambie contexto.
7. En cada Mac que quieras agregar, abrí el menú BatteryHub, activá **Compartir en la red local** y copiá su clave de pareo. Cada Mac conserva una identidad y clave independientes.
8. En el iPhone, autorizá la red local cuando iOS lo solicite, pegá la clave de esa Mac y tocá **Emparejar y leer**. Luego de validar la primera lectura, la clave queda guardada en Keychain separada por Mac.
9. Tras emparejar, el iPhone envía el inventario cifrado a esa Mac. También podés actualizarlo con **Sincronizar dispositivos con esta Mac**; mientras BatteryHub está activa, las nuevas lecturas vuelven a sincronizarse.

Para rotar una clave, elegí **Cambiar clave de pareo…** en el menú de esa Mac y confirmá. Esto invalida las claves guardadas en todos los iPhone para esa Mac; cada uno debe emparejarse de nuevo. Eliminar una Mac desde la lista del iPhone solo borra la clave local; rotá la clave en macOS para revocar copias anteriores.

Con el iPhone conectado y el Personal Team seleccionado, la instalación inicial también puede hacerse con `./scripts/install-iphone.sh <UDID>`. El companion de Watch se instala/ejecuta desde Xcode con el Watch emparejado; este proyecto no tiene un instalador watchOS independiente verificado.

No se necesita Internet para leer la batería local o intercambiar datos entre dispositivos de la misma red local una vez instaladas las apps. La Mac debe estar despierta y compartir habilitado para una lectura actual.

## Smart Stack y complicaciones

1. Instalá el companion de BatteryHub en el Apple Watch desde Xcode.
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
