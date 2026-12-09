# Ideas de Escenario y Mecánicas VR — QT Mod Port

Lista de ideas pendientes para pulir la ambientación de `Street.tscn` y las mecánicas de VR.

---

## 1. Detalles del Escenario (`Street.tscn`)
* **Rejillas en el piso con humo:** Rejillas metálicas debajo del jugador expulsando humo al compás del BPM (`Conductor`), intensificándose en *Censory-Overload* y *Termination*.
* **Máquinas de humo al lado de las TVs:** Máquinas de humo junto a las TVs que arrojen niebla densa a ras del suelo como ambientación.
* **Shader CRT / Scanlines en las TVs:** Agregar líneas de escaneo (*scanlines*) y sutil efecto CRT al shader AMOLED de las pantallas (`tv_amoled.shader`).
* **Luces industriales rotatorias:** Sirenas/balizas en las paredes o techo que roten continuamente e iluminen el callejón con luz roja/naranja durante las alertas y el drop.
* **Tiras LED en paredes:** Tiras LED a la izquierda y derecha de las paredes del callejón que cambien de color con la canción (rosado en *Carefree*, rojo/naranja en alertas, azul en BSOD) y reaccionen al beat.
* **Circuito de tuberías:** Tuberías recorriendo todas las paredes y detrás de las TVs formando un circuito industrial completo.
* **Vaporizadores en grietas de tuberías:** Partículas de vapor (`CPUParticles`) saliendo a presión de las uniones y grietas de los tubos (activables por eventos de la canción).
* **Metrónomos tipo reloj de péndulo con sierras:** Mini metrónomos en el escenario cuyo péndulo sean sierras reales oscilando al ritmo del BPM (`Conductor`).
* **Terremoto del entorno:** Vibración sutil en la posición del nodo `$Street` (nunca en la cámara VR para evitar mareos) sincronizada con cada impacto o sierra.
* **Vúmetro / Voltímetro analógico detrás:** Medidor de aguja estilo analógico en la pared trasera que marque el nivel de estrés/intensidad de la canción; cuando llegue a niveles extremos, la aguja tambalea frenéticamente.
* **2 sirenas tipo bomberos + tiras LED en paredes:** Dos sirenas rotativas en las paredes acompañadas de tiras LED sincronizadas con los estados de alerta.
* **Destrucción progresiva con continuidad entre canciones:**
  * **Clímax de *Censory-Overload*:** La pared del callejón se desmorona (y ese estado destruido se mantiene al empezar *Termination*).
  * **Clímax de *Termination*:** Se rompen las tuberías de vapor de la pared y caen/quedan tiradas en el suelo.
  * ***Cessation*:** Reutiliza el callejón ya destruido con las tuberías tiradas en el suelo como consecuencia de la batalla anterior.

### Elementos inspirados en *QT Rewired* (y detalles VR)
* **Panel eléctrico / caja de fusibles (pared izquierda):** Caja metálica con triángulo rojo de peligro y tubos bajando; puede parpadear y soltar chispas cuando hay alerta o sierra.
* **Tubería vertical con bridas/uniones (pared derecha):** Conectada al circuito de tuberías y vaporizadores.
* **Tacho de basura metálico con tapa:** Colocado junto a la pared/TVs; en los terremotos de *Termination* la tapa puede vibrar ligeramente.
* **Cajas de cartón selladas:** Cajas con cinta y flechas de orientación en las esquinas del callejón para dar volumen y profundidad en VR.
* **Crayones tirados en el suelo + cajita de crayones:** Crayones de colores (rosa, azul, rojo) junto a los dibujos de la pared para contar la historia visual de QT.
* **Cables gruesos por el suelo:** Cables saliendo detrás de cada TV conectando visualmente las pantallas con el panel eléctrico.
* **Banqueta / borde de concreto 3D:** Escalón bajo rodeando la base de las paredes para separar el asfalto del muro.
* **Cartel rasgado de *Missing*:** Colocado en 3D o con relieve/cinta en la pared derecha.

---

## 2. Mecánica Elegida: Expulsadores de Sierras en las Paredes
*(Sin modificar `QT_KB.glb`, 100% legible en VR y con tensión en 3 beats)*

* **Diseño:** Módulos rectangulares en las paredes (estilo lanzadores de discos/tazos) colocados en distintas posiciones (izquierda, derecha, arriba/centro), cada uno con una **mini pantallita** LED.
* **Secuencia en 3 beats (sincronizada con la música):**
  1. **Beat 1:** Suena el audio de alerta y **todas las pantallitas de los expulsadores se encienden** (atención).
  2. **Beat 2:** Se apagan los demás y **queda encendido únicamente el expulsador que va a disparar** (te avisa por dónde viene).
  3. **Beat 3:** La sierra sale disparada a toda velocidad desde ese expulsador; el jugador debe **agacharse o hacerse a un lado** según cuál disparó.

### Ideas complementarias de referencia

1. **Sierras proyectiles estilo *Beat Saber*:**
   * KB activa su sierra en la pose normal y **lanza una sierra circular 3D** (con chispas/estela roja) que viaja desde el fondo hacia el jugador.
   * Dependiendo de por dónde venga (arriba, izquierda o derecha), el jugador solo **se agacha** o **inclina la cabeza/torso a un lado**, manteniendo las manos libres para seguir golpeando las notas.
2. **Sierra en rieles con láser de trayectoria:**
   * Un riel en el suelo o paredes proyecta un **láser rojo de advertencia** 2 beats antes mostrando la línea exacta por donde pasará la sierra.
   * En el 3er beat pasa la sierra a toda velocidad:
     * Láser a la altura de la cabeza → **Agacharse** (`Player.camera.global_transform.origin.y < 0.9`).
     * Láser vertical en un lado → **Apartar la cabeza** hacia el lado libre (`x < -0.25` o `x > 0.25`).
3. **Sincronización con las TVs:**
   * Las TVs del escenario marcan el conteo (`1. ⚠  2. ⚠  3. 🪚`) mientras el láser/sierra te indica hacia qué lado esquivar, tal como ya hace [`Week_3.gd`](file:///c:/Desarrollo/Funkin-VR-QT-Mod-Port/scripts/game/weeks/week_3/Week_3.gd) con `shoot_boyfriend`.
