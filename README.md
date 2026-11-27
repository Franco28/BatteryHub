# BatteryHub

Aplicación nativa para consultar lecturas de batería de dispositivos Apple. Incluye apps para iPhone y Apple Watch (el Watch puede instalarse y funcionar sin instalar BatteryHub en el iPhone), además de una app de barra de menú para macOS. Los widgets usan WidgetKit y la app guarda sus datos localmente; no requiere cuentas ni servicios externos.

## Compatibilidad

| Plataforma | Sistema mínimo configurado | SDK de compilación |
| --- | --- | --- |
| iPhone | iOS 17 | iOS 27.2 con Xcode 27.2 |
| Apple Watch | watchOS 10 | watchOS 27.2 con Xcode 27.2 |
| Mac | macOS 14 | macOS 27.2 con Xcode 27.2 |

El proyecto está escrito en Swift 6 y SwiftUI. Xcode 27.2 incluye los SDK 27.2 para estas plataformas y requiere macOS Tahoe 26.6 o posterior. Los mínimos de sistema son los deployment targets configurados en el proyecto; las funciones disponibles dependen de las APIs de cada versión. [Notas oficiales de Xcode 27.2](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes).

## Funciones y límites conocidos

- **iPhone:** lee el nivel local con `UIDevice` y conserva lecturas conocidas localmente.
- **Apple Watch:** lee su propio nivel y puede intercambiar snapshots con el iPhone mediante WatchConnectivity. El sistema puede diferir las entregas.
- **Mac:** muestra el nivel de batería local en una app de barra de menú.
- **Widgets:** hay extensiones WidgetKit para Watch, iPhone y Mac. El widget de Mac muestra esa Mac y el último inventario sincronizado desde el iPhone; la copia remota vence después de 30 días sin sincronización.
- **Red local Mac–iPhone:** permite emparejar varias Macs con claves independientes, rotar la clave de una Mac y sincronizar el inventario cifrado mientras las apps están activas. El flujo todavía requiere validación en Wi-Fi físico.
- **Historial:** guarda lecturas recibidas localmente durante un máximo de 30 días y ofrece gráficos de 24 horas/7 días. No crea muestras durante periodos sin lecturas.
- **Recuperación local:** la lista usa un archivo versionado, copia de seguridad y recuperación por registro cuando un dato está dañado.
- **Alertas:** notificaciones locales por umbral, evaluadas cuando llega una lectura.
- No se implementó lectura de AirPods ni sincronización con servicios externos. Una lectura ausente permanece ausente; la app no la presenta como 0 %.
- La compilación de las extensiones no confirma la firma ni el acceso a App Groups en un Personal Team. Revisá [Instalación](Documentation/INSTALLATION.md) y [Firma](Documentation/SIGNING.md) antes de instalar en hardware.

## Abrir, compilar y ejecutar

1. Instalá Xcode 27.2 en un Mac con macOS Tahoe 26.6 o posterior.
2. Cloná el repositorio y abrí `BatteryHub.xcodeproj` en Xcode.
3. Para simulador, elegí el scheme `BatteryHub`, `BatteryHub Watch App` o `BatteryHub macOS`, y un destino compatible. Ejecutá con **Product → Run**. El Watch Simulator ejecuta el companion; para probar WatchConnectivity real se necesita un iPhone y un Apple Watch emparejados.
4. Desde Terminal también podés verificar el entorno y compilar los tres schemes:

   ```sh
   ./scripts/verify-environment.sh
   ./scripts/build.sh
   ./scripts/test.sh
   ```

Los scripts esperan Xcode en `/Applications/Xcode.app` por defecto. Si está en otra ubicación, asigná `DEVELOPER_DIR` a su carpeta `Contents/Developer`, por ejemplo `DEVELOPER_DIR=/ruta/a/Xcode.app/Contents/Developer ./scripts/build.sh`.

## Instalar en dispositivos

Para ejecutar en un dispositivo propio, conectalo al Mac, agregá tu cuenta Apple a Xcode y seleccioná tu Personal Team en **Signing & Capabilities** para los targets de app y widget que vayas a instalar. Para instalar solo en Watch, firmá `BatteryHub Watch App` y `BatteryHub Watch Widget`; no hace falta instalar BatteryHub en iPhone. Xcode debe poder crear perfiles para los grupos configurados. Si cambiás bundle IDs, mantené el identificador del companion Watch vinculado a la app iOS. La autorización de firma y App Groups depende de la cuenta y debe confirmarse en Xcode.

- **iPhone:** seleccioná el scheme `BatteryHub`, el iPhone como destino y presioná **Run**. Como alternativa, con el dispositivo conectado, ejecutá `./scripts/install-iphone.sh <UDID>` después de configurar la firma.
- **Apple Watch:** el reloj debe estar emparejado con un iPhone, pero BatteryHub no necesita instalarse en ese iPhone para funcionar en el Watch. En Xcode seleccioná el scheme `BatteryHub Watch App`, elegí el Apple Watch como destino y presioná **Run**. La app y su widget leen la batería local; para recibir el inventario del iPhone, instalá y abrí también BatteryHub en el iPhone para habilitar WatchConnectivity.
- **Mac:** seleccioná el scheme `BatteryHub macOS`, elegí **My Mac** y presioná **Run**. La app aparece en la barra de menú.
- **Widgets:** instalá primero la app anfitriona y abrila una vez. Después agregá BatteryHub desde la galería de widgets del iPhone, Smart Stack o esfera compatible del Watch, o la galería del escritorio/Centro de notificaciones de macOS.

Los perfiles gratuitos de Personal Team tienen vencimiento y pueden requerir volver a ejecutar desde Xcode. Consultá el flujo detallado para cada plataforma en [Instalación](Documentation/INSTALLATION.md) y [Firma gratuita y renovación](Documentation/SIGNING.md).

## Documentación

- [Arquitectura](Documentation/ARCHITECTURE.md)
- [Instalación](Documentation/INSTALLATION.md)
- [Seguridad y privacidad](Documentation/SECURITY.md)
- [Pruebas](Documentation/TESTING.md)
- [Protocolo de red](Documentation/NETWORK_PROTOCOL.md)
- [Firma y renovación](Documentation/SIGNING.md)
- [Solución de problemas](Documentation/TROUBLESHOOTING.md)
- [Limitaciones conocidas](Documentation/KNOWN_LIMITATIONS.md)
