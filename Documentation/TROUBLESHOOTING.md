# Solución de problemas

- **`xcodebuild` no encuentra Xcode:** seleccioná Xcode instalado o definí `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` para el comando.
- **El porcentaje de iPhone aparece como raya:** algunos simuladores/devices pueden no entregar un valor mientras el monitoreo está deshabilitado o el sistema informa estado desconocido. BatteryHub no lo reemplaza por cero.
- **El Watch no muestra otros dispositivos:** abrí BatteryHub en el iPhone y el Watch. WatchConnectivity solo puede entregar datos cuando el sistema activa la transferencia; no es una conexión continua.
- **La Mac no aparece en el iPhone:** activá Compartir en la red local en el menú de macOS, comprobá que ambos equipos estén en la misma Wi-Fi y aceptá el permiso de red local en iOS.
- **Xcode rechaza la firma:** seleccioná tu Personal Team en cada target y revisá el identificador de bundle. No pegues contraseñas ni certificados en scripts.
- **App Groups/widgets:** no están configurados ni soportados por esta build.
- **Alertas:** iOS puede entregarlas cuando BatteryHub recibe una lectura nueva; revisá el permiso de notificaciones en Configuración.
