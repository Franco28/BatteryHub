# Guía del proyecto BatteryHub

- Mantener el alcance en APIs públicas de Apple y uso local sin servicios externos.
- No presentar datos sintéticos como lecturas. Una lectura ausente se representa como `nil`, nunca como 0 %.
- Mantener el modelo de dominio en `Shared/BatteryDevice.swift`; las fuentes de cada sistema permanecen dentro de su target.
- Usar Swift 6, SwiftUI y concurrencia estructurada. La app de Watch recibe datos mediante WatchConnectivity, que puede diferir entregas.
- No agregar App Groups, background modes, capacidades de firma o credenciales sin comprobar disponibilidad en Personal Team y documentar el resultado.
- Ejecutar `./scripts/build.sh` y `./scripts/test.sh` después de cambios de implementación. Los equipos físicos no están disponibles en el entorno de desarrollo por defecto.
- No afirmar que existe emparejamiento de red, widgets, soporte de AirPods o renovación automática mientras esas funciones no estén implementadas y verificadas.
