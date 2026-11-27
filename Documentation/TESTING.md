# Pruebas

## Ejecutadas

`./scripts/test.sh` ejecuta 23 pruebas Swift Testing para:

- lecturas válidas/ausentes, identidad y validación al decodificar;
- cifrado AES-GCM, cliente y solicitudes antiguas, sincronización de inventario y rechazo de claves incorrectas;
- límites de snapshots, selección y tamaño de widgets;
- deduplicación, histéresis y reinicio de alertas;
- identidad estable y cuentas de pareo separadas por Mac;
- persistencia versionada, migración del formato anterior, recuperación desde backup y rescate de registros válidos;
- historial, deduplicación, retención y persistencia;
- protección contra replay y frames TCP fragmentados, grandes o malformados.

`./scripts/build.sh` compiló correctamente iOS Simulator, macOS y watchOS Simulator con firma desactivada usando Xcode 27.2 y SDK 27.2.

## Pendiente en hardware

No hay pruebas UI automatizadas ni iPhone/Watch físicos conectados. Deben verificarse en equipos emparejados: Bonjour entre Macs, parear dos Macs, rotar la clave y volver a emparejar, cliente sin clave válida, sincronización del inventario al widget Mac, expiración tras 30 días, modo avión, permiso de red local, bloqueo del iPhone, suspensión de Mac y acceso a App Groups firmado.

También requieren prueba física WatchConnectivity y refresco de widgets desde sus galerías. Las pruebas unitarias del protocolo y la compilación no sustituyen la verificación de la red local ni de los perfiles Personal Team.
