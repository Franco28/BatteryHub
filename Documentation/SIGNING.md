# Firma gratuita y renovación

Los targets usan firma automática con un identificador de equipo heredado del proyecto base. Debe seleccionarse el Personal Team propio en Xcode y confirmarse que Xcode puede crear perfiles para los identificadores de app, macOS y Watch. Esta verificación no se pudo hacer aquí porque no había dispositivo físico ni sesión de firma comprobada.

Los grupos configurados son `group.franco28.BatteryHub.watch` para Watch, `group.franco28.BatteryHub.ios` para iOS y `group.franco28.BatteryHub.macOS` para macOS. Cada app comparte el grupo con su extensión de widget. Apple confirma que el App Group del target watchOS no depende de membresía paga; la autorización de los grupos iOS/macOS en los perfiles Personal Team no se verificó en este entorno. Xcode debe resolverlos con la cuenta elegida antes de ejecutar en hardware.

Apple indica que con Personal Team los perfiles de instalación vencen a los 7 días; también hay límites de apps, dispositivos e identificadores. Tras el vencimiento, la renovación soportada es asistida: conectar los dispositivos, abrir el proyecto en Xcode, seleccionar el Personal Team y volver a compilar/ejecutar. La instalación automatizada sobre una app ya instalada y la conservación de todos sus datos deben verificarse en hardware.

`./scripts/profile-expiry.py` inspecciona perfiles locales sin modificarlos. `./scripts/build.sh` compila sin firma. Para permitir a Xcode administrar perfiles cuando el usuario ya inició sesión, ejecutá manualmente:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project BatteryHub.xcodeproj -scheme BatteryHub -allowProvisioningUpdates -destination 'generic/platform=iOS' build
```

`./scripts/install-iphone.sh <UDID>` compila con firma automática y usa `devicectl device install app` en un iPhone conectado; no desinstala antes. Este flujo no se ejecutó aquí porque no había iPhone físico. Los widgets deben instalarse con su app anfitriona y probarse desde las galerías de widget de cada plataforma.

No hay un script que guarde credenciales, cree certificados por fuera de Xcode, instale launchd o intente renovar en segundo plano. No se afirma que el período de siete días haya cambiado.
