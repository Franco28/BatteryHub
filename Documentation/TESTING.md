# Pruebas

## Ejecutadas

`./scripts/test.sh` ejecuta ocho casos Swift Testing para validación del porcentaje, diferencia entre 0 % y ausencia de dato, estados y serialización JSON, autenticación AES-GCM/tamper, rechazo de nonces repetidos y reconstrucción/límites de frames TCP.

`./scripts/build.sh` compila iOS Simulator, macOS y watchOS Simulator con firma desactivada.

El build incorpora `BatteryHub iOS Widget` en la app iOS, `BatteryHub macOS Widget` en la app Mac y `BatteryHub Watch Widget` en el companion. Se instaló y lanzó la app iOS en el simulador iPhone 18 Pro después de agregar su extensión; no se probó la colocación/configuración desde la galería de widgets.

También se ejecutó `xcodebuild analyze` para los targets iOS, macOS y watchOS; los tres análisis finalizaron sin errores ni advertencias.

La última ejecución local usó Xcode 27.2 y los SDK/simuladores 27.2. Los mínimos de despliegue siguen siendo iOS 17, watchOS 10 y macOS 14; esa decisión de compatibilidad no limita la compilación ni el uso de las APIs públicas actuales en los sistemas 27.

Se instalaron y lanzaron manualmente la app iOS en el simulador iPhone 18 Pro y el target watchOS en el simulador Series 12. El simulador reportó la batería como desconocida y la UI mostró “—” correctamente. La app de macOS también arrancó en el MacBook Pro M5 Pro anfitrión; `pmset -g batt` reportó la batería interna, pero no se capturó una lectura desde la interfaz de BatteryHub. No se pudo emparejar ese simulador Watch porque ya había agotado su cupo de emparejamientos; WatchConnectivity no quedó probado.

## Pendientes

No hay pruebas UI automatizadas ni iPhone/Watch físicos conectados. Deben verificarse en equipos emparejados: entrega de snapshots en ambas direcciones, bloqueo del iPhone, modo avión, pérdida de conexión, permiso de red local, descubrimiento Bonjour, lectura Mac-iPhone, clave incorrecta, repetición de un frame, suspensión de Mac, perfil gratuito vencido y reinstalación conservando datos.

Las pruebas de integración de descubrimiento, pareo, cifrado y lectura Mac-iPhone están pendientes de hardware y red real; por eso el prototipo no se presenta como integración lista para uso. WidgetKit compila y se embebe dentro del target del Watch, pero la vista en esfera, la configuración, el presupuesto de timeline y el App Group firmado aún requieren un Apple Watch físico. Tampoco se hicieron pruebas de AirPods, alertas del centro de notificaciones ni registro de inicio de sesión en macOS.
