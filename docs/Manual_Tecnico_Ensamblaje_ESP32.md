# Manual Técnico de Ensamblaje y Conexiones del Proyecto ESP32

> **Fuente:** `C:\Users\BernabeA.LAPTOP-KB1N2IHM\BERNA\UCV\VIII CICLO\GESTIÓN DE IOT\Manual Técnico de Ensamblaje - Proyecto ESP32.md.pdf` (7 páginas).
> **Extracción:** Python 3 con `python` y **PyMuPDF (`fitz`)**; `pg.get_text()` por página. `pypdf` también estaba disponible y extrajo el texto, pero con saltos de línea fragmentados, por lo que se usó PyMuPDF para la transcripción legible.
> Comando equivalente:
> ```powershell
> python -c "import fitz; p=r'...\Manual Técnico de Ensamblaje - Proyecto ESP32.md.pdf'; d=fitz.open(p); open('manual.txt','w',encoding='utf-8').write('\n\n'.join(pg.get_text() for pg in d))"
> ```
> Se normalizaron saltos de línea y se convirtieron las tablas a Markdown; **no se modificaron los valores técnicos**.

> **Nota de coherencia del repositorio (no parte del manual):** el manual describe el prototipo físico con un módulo **IRF520** en `GPIO 23`. El firmware de este repo mantiene `GPIO 23` reservado para la bomba, pero el control automático definitivo requiere un **driver MOSFET compatible con lógica 3.3 V**; el IRF520 se conserva solo como referencia del montaje documentado. Ver [`GUIA_CONEXION_DISPOSITIVOS_IOT.md`](./GUIA_CONEXION_DISPOSITIVOS_IOT.md) y [`firmware/README.md`](../firmware/README.md).

---

## 1. Descripción General y Regla de Seguridad

Este documento detalla la arquitectura eléctrica, las tablas de asignación de pines, el procedimiento de cableado paso a paso y la distribución física real del sistema basado en una placa **ESP32 DOIT de 30 pines**.

El proyecto integra:

- Control angular de un **servomotor SG90**.
- Medición de peso mediante una **celda de carga de 5 kg** con módulo amplificador **HX711**.
- Medición de nivel de agua sin contacto mediante un sensor ultrasónico **AJ-SR04M**.
- Accionamiento de una **bomba de agua DC** gobernada por un módulo **MOSFET IRF520** con protección inductiva.

**Regla fundamental de seguridad:** todo el montaje físico y cableado sobre el tablero y la protoboard debe ejecutarse con la **fuente de alimentación externa de 5 V** y el **cable USB completamente desconectados**. El circuito únicamente recibirá energía una vez finalizada y auditada la totalidad de las conexiones.

## 2. Lista de Materiales (BOM)

- **Microcontrolador:** 1 placa de desarrollo ESP32 DOIT de 30 pines.
- **Alimentación y conmutación:** 1 protoboard estándar de 830 puntos, 1 fuente regulada externa de 5 V DC, 1 adaptador DC Jack hembra (terminales `+` y `-`) y 1 interruptor basculante de 2 terminales.
- **Sensores:**
  - 1 celda de carga de 5 kg con su módulo amplificador/conversor HX711.
  - 1 sensor ultrasónico a prueba de agua AJ-SR04M (placa de control de 4 pines: `5V`, `TRIG`, `ECHO`, `GND` y sonda ultrasónica cableada).
- **Actuadores y etapa de potencia:**
  - 1 micro servomotor SG90 (color azul).
  - 1 módulo controlador MOSFET IRF520 (placa roja con borneras azules).
  - 1 bomba de agua DC sumergible con manguera de salida.
- **Componentes pasivos y cableado:**
  - 1 resistencia de **1 kΩ / 1000 Ω** (bandas: marrón, negro, rojo, dorado).
  - 1 resistencia de **2 kΩ / 2000 Ω** (bandas: rojo, negro, rojo, dorado).
  - 1 diodo rectificador **1N4007** (cuerpo negro con franja plateada en el cátodo).
  - Cables jumper Dupont (macho-macho, hembra-macho y hembra-hembra).

## 3. Arquitectura Eléctrica y Tablas de Referencia

El sistema organiza su alimentación mediante dos buses principales en los rieles laterales de la protoboard (uno exclusivo para `+5 V` y otro para tierra común `GND`), separando estrictamente los periféricos de potencia que operan a 5 V respecto a la lógica de 3.3 V del ESP32.

### 3.1 Distribución de alimentación (rieles y nodos)

Se utilizan los rieles laterales derechos de la protoboard (línea roja `+` y línea azul `-`) como buses maestros:

| Bus / nodo eléctrico | Nivel de tensión | Componentes conectados |
|---|---|---|
| Riel rojo `+` (protoboard) | `+5 V` (potencia) | Salida del interruptor principal, cable rojo del SG90, pin `5V` del AJ-SR04M, pin `VCC` del IRF520 y borne `VIN` del IRF520. |
| Riel azul `-` (protoboard) | `GND` (tierra común) | Terminal `-` del DC Jack, un pin `GND` del ESP32, cable marrón del SG90, pin `GND` del HX711, pin `GND` del AJ-SR04M, pin `GND` pequeño y borne `GND` grande del IRF520, y extremo libre de la resistencia de 2 kΩ. |
| Pin `3V3` (ESP32) | `+3.3 V` (lógica) | Alimentación **exclusiva** del pin `VCC` del módulo HX711. |
| Pin `VIN` (ESP32) | Entrada regulador | **Sin conexión** mientras el microcontrolador se programe y alimente mediante USB. |

### 3.2 Asignación de pines del ESP32 (GPIO)

| Pin ESP32 | Componente destino | Pin / cable del componente | Función y consideraciones |
|---|---|---|---|
| `GPIO 18` | Servomotor SG90 | Cable naranja (señal) | Envía la señal PWM para el posicionamiento del servo. |
| `GPIO 32` | Módulo HX711 | Pin `DT` (datos) | Recibe la trama digital de peso desde el conversor. |
| `GPIO 33` | Módulo HX711 | Pin `SCK` (reloj) | Provee los pulsos de reloj para sincronizar la lectura. |
| `GPIO 05` | Sensor AJ-SR04M | Pin `TRIG` (disparo) | Envía el pulso de activación ultrasónica (admite señal directa de 3.3 V). |
| `GPIO 19` | Sensor AJ-SR04M | Nodo divisor (`ECHO`) | Recibe el eco reducido de 5 V a 3.3 V. **Nunca conectar directo sin divisor.** |
| `GPIO 23` | Módulo IRF520 | Pin `SIG` (señal) | Activa o desactiva la compuerta del MOSFET para encender la bomba. |

## 4. Procedimiento Detallado de Ensamblaje

### Etapa 1: Protoboard, DC Jack e interruptor de alimentación

1. Asignar los rieles laterales derechos: toda la línea roja `+` opera exclusivamente como bus de `+5 V`; toda la línea azul `-` como bus común de tierra `GND`.
2. Si los rieles están divididos eléctricamente en su tramo central, puentear ambas mitades con un jumper corto para garantizar continuidad de extremo a extremo.
3. Conectar el terminal negativo (`-`) del adaptador DC Jack directamente al riel azul (`GND`).
4. Soldar dos cables jumper (A y B) a las dos patitas del interruptor basculante de 2 terminales (sin polaridad específica).
5. Unir el terminal positivo (`+`) del DC Jack con el cable A de entrada del interruptor (fila libre de cinco puntos o unión directa aislada).
6. Conectar el cable B de salida del interruptor directamente a la parte superior del riel rojo (`+5 V`). Mantener conductores cortos y soldaduras firmes.

### Etapa 2: Conexión del ESP32 DOIT (30 pines)

1. Durante la programación y las pruebas por USB, el pin `VIN` del ESP32 debe permanecer **completamente desconectado**, sin recibir voltaje desde el riel de 5 V.
2. Tomar un **único** pin `GND` del ESP32 y conectarlo con un jumper al riel azul (`GND`), concentrando allí las tierras de todos los sensores y actuadores sin ocupar más pines `GND` de la placa.
3. En el montaje físico sobre el tablero, el ESP32 se conecta de forma externa con cables jumper hembra-macho sobre sus hileras de pines (`GPIO 18`, `GPIO 19`, `GPIO 05`, `GPIO 23`, `GPIO 32`, `GPIO 33`, `3V3` y `GND`), pasando el haz por la ranura inferior calada del panel para facilitar el acceso al puerto micro-USB.

### Etapa 3: Servomotor SG90 y subsistema de pesaje (HX711)

**Servo SG90:** cable rojo al riel rojo de `+5 V`, cable marrón al riel azul de `GND` y cable naranja de señal al `GPIO 18`.

**Celda de carga de 5 kg → HX711** (código de colores estándar):

| Cable de la celda | Terminal HX711 |
|---|---|
| Rojo | `E+` |
| Negro | `E-` |
| Verde | `A+` |
| Blanco | `A-` |

**Cabezal digital del HX711** (`GND`, `DT`, `SCK`, `VCC`):

- `VCC` → **obligatoriamente `3V3` del ESP32**, nunca al riel de 5 V.
- `GND` → riel azul.
- `DT` → `GPIO 32`.
- `SCK` → `GPIO 33`.

### Etapa 4: Sensor ultrasónico AJ-SR04M y divisor de tensión

El módulo azul del AJ-SR04M (versión de 4 pines con conector blanco para la sonda) se ubica en el lateral izquierdo del panel:

- `5V` → riel rojo de `+5 V`.
- `GND` → riel azul.
- `TRIG` → `GPIO 05` directo (admite señal de disparo de 3.3 V sin adaptación).
- `ECHO` → **divisor resistivo** en la zona inferior de la protoboard (filas 20 y 23):

1. El cable del pin `ECHO` ingresa en una fila libre (fila 23) y se conecta a un extremo de la resistencia de **1 kΩ** (marrón, negro, rojo, dorado).
2. El otro extremo de la 1 kΩ se inserta en una fila adyacente (fila 20), creando el nodo divisor.
3. En la fila 20 convergen exactamente tres conexiones: salida de la 1 kΩ, jumper hacia el `GPIO 19` del ESP32 y un extremo de la resistencia de **2 kΩ** (rojo, negro, rojo, dorado).
4. El extremo opuesto de la 2 kΩ se inserta directamente en el riel azul (`GND`), completando la reducción de 5 V a 3.3 V seguros.

### Etapa 5: Etapa de potencia (IRF520), bomba y diodo 1N4007

El módulo controlador MOSFET IRF520 (placa roja fijada a la derecha de la protoboard) gobierna el encendido de la bomba.

**Pines pequeños de control:**

- `SIG` → `GPIO 23` del ESP32.
- `VCC` → riel rojo de `+5 V`.
- `GND` → riel azul.

**Bornera azul de entrada de potencia:**

- `VIN` → riel rojo de `+5 V`.
- `GND` → riel azul (dos conductores independientes del módulo conectados al bus de tierra).

**Bornera azul de salida (`V+` / `V-`):** bomba DC y diodo 1N4007 de protección contra picos inductivos (**nunca** colocarlo entre `VIN` y `GND`):

- En el tornillo `V+`: cable rojo positivo `(+)` de la bomba **y** la pata del 1N4007 correspondiente a la franja plateada (**cátodo**).
- En el tornillo `V-`: cable negro negativo `(-)` de la bomba **y** la pata del 1N4007 sin franja (**ánodo**).

## 5. Disposición Física del Tablero de Montaje y Aislamiento

Todos los módulos están fijados sobre un panel rígido vertical con ranuras pasacables para ordenar el cableado y aislar la electrónica del agua:

- **Zona central superior:** protoboard en posición vertical, buses de `+5 V` y `GND` en su lateral derecho y divisor resistivo en las filas inferiores.
- **Lateral izquierdo:** placa controladora azul del AJ-SR04M fijada al panel con sus cuatro pines hacia la derecha y el cable blindado de la sonda dirigido hacia la zona de medición.
- **Zona inferior central:** módulo HX711 inmediatamente debajo de la protoboard, junto a una ventana calada por donde cruzan los cables hacia el ESP32, la celda de carga y el servomotor.
- **Lateral derecho:** módulo IRF520 a media altura a la derecha de la protoboard; en la esquina inferior derecha, el DC Jack junto al interruptor general de encendido.

**Seguridad hidráulica y precisión de lectura:**

- **Estanqueidad:** únicamente la bomba sumergible y su manguera de impulsión deben entrar en contacto con el agua. El ESP32, la protoboard, la fuente de 5 V, el HX711 y el IRF520 deben permanecer completamente secos.
- **Ubicación de la sonda AJ-SR04M:** instalar la sonda redonda **fuera del agua**, apuntando de forma estrictamente **vertical** hacia la superficie del líquido y sin inclinación hacia las paredes del recipiente para evitar ecos parásitos. Respetar la zona muerta cercana del sensor; las lecturas alrededor de los **20 cm** demostraron ser estables en las pruebas previas.

## 6. Auditoría Pre-Energizado, Encendido y Pruebas Escalonadas

### 6.1 Lista de verificación visual y de continuidad

Antes de aplicar energía, revisar físicamente cada punto:

- [ ] Los rieles rojo (`+5 V`) y azul (`GND`) de la protoboard no presentan cortocircuito entre sí.
- [ ] El riel rojo reúne exclusivamente la salida del interruptor, el cable rojo del SG90, el pin `5V` del AJ-SR04M y los terminales `VCC` y `VIN` del IRF520.
- [ ] El riel azul concentra el negativo del DC Jack, el `GND` del ESP32, el cable marrón del SG90, el `GND` del HX711, el `GND` del AJ-SR04M, ambos `GND` del IRF520 y la pata libre de la resistencia de 2 kΩ.
- [ ] El módulo HX711 está alimentado desde `3V3` del ESP32 y **no** desde el riel de 5 V.
- [ ] La señal `ECHO` del AJ-SR04M pasa obligatoriamente por el divisor resistivo (1 kΩ / 2 kΩ) antes de llegar al `GPIO 19`.
- [ ] La bomba respeta la polaridad (rojo en `V+`, negro en `V-`) y la franja plateada del diodo 1N4007 apunta hacia `V+`.

### 6.2 Secuencia de encendido y nota técnica sobre el IRF520

Una vez verificadas todas las conexiones:

1. Conectar primero el cable USB al ESP32.
2. Conectar después la fuente externa de 5 V al DC Jack.
3. Accionar finalmente el interruptor a la posición de encendido (`I`).

La validación de firmware debe realizarse de forma escalonada, comprobando en orden:

1. Comunicación del ESP32.
2. Barrido del servomotor SG90.
3. Tara y lectura del HX711.
4. Distancia medida por el AJ-SR04M.
5. Accionamiento de la bomba mediante el IRF520.

**Nota técnica final:** si la bomba funciona con menor caudal del esperado aun estando bien cableada, se debe a que el MOSFET **IRF520 requiere un voltaje de compuerta (VGS) superior a los 3.3 V** que entrega el ESP32 para saturarse por completo. **Bajo ninguna circunstancia debe aplicarse 5 V al pin `GPIO 23`** para intentar compensarlo, ya que se dañaría el microcontrolador. Si se requiere mayor potencia en la bomba, la solución correcta consiste en sustituir únicamente ese módulo por un **controlador MOSFET compatible con lógica de 3.3 V**.
