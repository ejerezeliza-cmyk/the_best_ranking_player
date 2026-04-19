# Explicación del Código — The Best Ranking Player

---

## Estructura del Proyecto

Flutter es un framework **multiplataforma**: el mismo código Dart corre en Android, web (Chrome/Edge) y Windows. No hay código separado por plataforma — todo vive en `lib/`.

```
lib/
├── main.dart                  ← Punto de entrada
├── firebase_options.dart      ← Configuración de Firebase (auto-generado)
├── models/                    ← Datos / estructuras
│   ├── user_model.dart
│   └── player_model.dart
├── services/                  ← Lógica de negocio / acceso a datos
│   ├── auth_service.dart
│   └── database_service.dart
└── screens/                   ← Pantallas de la UI
    ├── auth_screen.dart
    ├── register_screen.dart
    ├── forgot_password_screen.dart
    ├── home_screen.dart
    └── player_registration_screen.dart
```

---

## 1. Arranque — `main.dart`

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();        // Inicializa el motor de Flutter
  await Firebase.initializeApp(...);                // Conecta con Firebase
  FirebaseDatabase.instanceFor(...).setLoggingEnabled(true); // Activa logs de RTDB
  runApp(const MyApp());                            // Lanza la app
}
```

`MyApp` configura el tema visual (deepPurple, Material 3) y define que la primera pantalla es `AuthScreen`.

---

## 2. Modelos — "¿Qué forma tienen los datos?"

### `UserModel` (models/user_model.dart)

Representa un usuario registrado en el sistema.

```dart
final String uid;        // ID único de Firebase Auth
final String email;
final String firstName;
final String lastName;
final String? secondLastName;  // opcional (el ? significa nullable)
final String? sexo;
final DateTime? fechaNacimiento;
```

- `fullName` es un **getter** — se calcula al momento de leerlo, no se guarda:
  ```dart
  String get fullName => 'Elizabeth Jerez Cerda'  // une los apellidos
  ```
- `toMap()` convierte el objeto a un `Map` para guardarlo en Firebase
- `fromMap()` es un **factory** — reconstruye el objeto desde datos de Firebase

### `Player` (models/player_model.dart)

Representa un jugador en una sesión de juego. El sistema de puntos funciona así:

| Resultado | Puntos |
|-----------|--------|
| Victoria  | 3      |
| Empate    | 2      |
| Derrota   | 1      |

```dart
int get totalPoints => (wins * 3) + (draws * 2) + (losses * 1);

// Ejemplo: jugador con 2 victorias, 1 empate, 1 derrota (4 juegos):
// totalPoints = 6 + 2 + 1 = 9
// maxPoints   = 4 * 3     = 12
// porcentaje  = 9/12 * 100 = 75%
```

El ranking ordena por `pointsPercentage` (no por puntos totales), lo que es más justo cuando los jugadores tienen diferente número de partidas.

---

## 3. Servicios — "¿Cómo hablo con Firebase?"

### `DatabaseService` (services/database_service.dart)

```dart
static final FirebaseDatabase db = FirebaseDatabase.instanceFor(
  app: Firebase.app(),
  databaseURL: 'https://the-best-ranking-player-default-rtdb.firebaseio.com',
);
```

`db` es **`static`** — existe una sola instancia compartida en toda la app. Cualquier archivo que haga `DatabaseService.db` obtiene la misma conexión.

`getSexoOptions()` lee el nodo `Sexo` del árbol JSON de Firebase:
```
Firebase RTDB
└── Sexo
    ├── Masculino: "M"
    └── Femenino: "F"
```
Si la lectura falla (sin internet, etc.), devuelve un mapa por defecto como fallback.

### `AuthService` (services/auth_service.dart)

Es un **Singleton** — solo existe una instancia en toda la app:
```dart
static final AuthService _instance = AuthService._internal();
factory AuthService() {
  return _instance;  // siempre devuelve la misma instancia
}
```

Los métodos devuelven un **record** de Dart (tupla):
```dart
(bool success, String message, UserModel? user)

// Ejemplo de uso:
final result = await authService.loginUser(...);
if (result.$1) {          // result.$1 = el bool (éxito/fallo)
  final user = result.$3; // result.$3 = el UserModel
}
```

**Flujo de `registerUser()`:**
1. Crea usuario en Firebase Auth (`createUserWithEmailAndPassword`)
2. Lee el nodo `Usuario` en RTDB para saber cuántos usuarios hay
3. Genera una clave correlativa: `usuario001`, `usuario002`, etc.
4. Guarda los datos del usuario en `RTDB/Usuario/usuarioXXX`
5. Crea y devuelve un `UserModel` local

---

## 4. Pantallas — "¿Qué ve el usuario?"

### Conceptos clave de Flutter

| Concepto | Descripción |
|----------|-------------|
| `StatefulWidget` | Pantalla que puede cambiar (tiene estado interno, como un formulario) |
| `StatelessWidget` | Pantalla que no cambia (solo muestra datos fijos) |
| `setState()` | Le dice a Flutter "algo cambió, vuelve a dibujar" |
| `mounted` | Verifica si la pantalla todavía está visible antes de actualizar |
| `Navigator` | Controla la navegación entre pantallas |

### Flujo de navegación

```
AuthScreen
   ├── [login exitoso]      → HomeScreen
   ├── [demo login]         → HomeScreen (usuario demo, sin Firebase)
   ├── [registrarse]        → RegisterScreen → vuelve a AuthScreen
   └── [olvidé contraseña]  → ForgotPasswordScreen → vuelve a AuthScreen

HomeScreen
   ├── [Modo Cara a Cara]       → PlayerRegistrationScreen(gameMode: 'CaraACara')
   ├── [Modo Ataque Enfrentado] → PlayerRegistrationScreen(gameMode: 'AtaqueEnfrentado')
   └── [Cerrar Sesión]          → AuthScreen

PlayerRegistrationScreen
   ├── Elegir cantidad de jugadores (1-6)
   ├── Formulario por jugador (nombre, V, E, D)
   ├── [Registrar Jugador]  → guarda individualmente en RTDB
   ├── [Ver Ranking]        → ordena por % de puntos, guarda todos en RTDB
   ├── [Ver Mejor Jugador]  → animación 3s → muestra ganador
   └── [Volver]             → HomeScreen
```

### `AuthScreen` (screens/auth_screen.dart)

Tiene dos modos de login:
- **Login real**: llama a `AuthService.loginUser()`, si `result.$1 == true` navega a `HomeScreen`
- **Demo login**: crea un `UserModel` falso localmente sin tocar Firebase

```dart
// Navegación que reemplaza la pantalla (no puede volver atrás con el botón Back)
Navigator.of(context).pushReplacement(
  MaterialPageRoute(builder: (context) => HomeScreen(user: result.$3!)),
);
```

### `PlayerRegistrationScreen` (screens/player_registration_screen.dart)

Es la pantalla más compleja. Tiene 4 estados que se alternan con `setState`:

```
Estado inicial
    ↓ usuario elige cantidad y llena formularios
showRanking = true          → muestra tabla de posiciones ordenada
    ↓ presiona "Ver Mejor Jugador"
isCalculating = true        → muestra animación de búsqueda (3 segundos)
    ↓ automáticamente después de 3 segundos
showBestPlayer = true       → muestra el ganador con animación de entrada
```

Las animaciones usan dos `AnimationController`:
- `_animationController` — anima la entrada del círculo dorado (escala + rotación)
- `_calculatingController` — hace el efecto de "pulsación" del ícono 🔍 en loop continuo

---

## 5. Web vs Android — ¿Qué cambia?

| Aspecto | Web (Chrome/Edge) | Android |
|---------|-------------------|---------|
| Código Dart | **Idéntico** | **Idéntico** |
| Compilación | Dart → JavaScript | Dart → ARM64 nativo |
| Firebase Auth | SDK web (JS) | SDK Android (Java) |
| Firebase RTDB | Conexión WebSocket | Conexión WebSocket |
| Instalación | Abre en el navegador | Instala APK en el dispositivo |
| `firebase_options.dart` | Usa la config `web:` | Usa la config `android:` |

`firebase_options.dart` contiene configuraciones separadas por plataforma — Flutter elige automáticamente la correcta al compilar.

---

## 6. Flujo completo de una sesión típica

```
1.  App abre         → main.dart inicializa Firebase
2.  AuthScreen       → usuario ingresa email + contraseña
3.  AuthService      → Firebase Auth valida credenciales
4.  Si OK            → HomeScreen recibe UserModel
5.  Usuario elige    → "Modo Cara a Cara"
6.  PlayerScreen     → usuario elige 3 jugadores
7.  Llena formularios → presiona "Registrar Jugador"
                       → DatabaseService guarda en RTDB/RegistroJugadores
8.  "Ver Ranking"    → jugadores se ordenan por % de puntos
                       → _guardarJugadoresEnRTDB() guarda todos en Firebase
9.  "Ver Mejor"      → 3s de animación → muestra ganador con efecto dorado
10. "Volver"         → regresa a HomeScreen
```

---

## 7. ¿Cómo se obtiene al Mejor Jugador de la Semana?

El proceso tiene tres etapas: **calcular**, **animar** y **mostrar**.

### Etapa 1 — Ordenamiento (en `_submitPlayers`)

Cuando el usuario presiona "Ver Ranking", los jugadores se ordenan con este criterio:

```dart
players.sort((a, b) {
  final pctCompare = b.pointsPercentage.compareTo(a.pointsPercentage);
  if (pctCompare != 0) return pctCompare;       // 1er criterio: % de puntos
  return b.totalPoints.compareTo(a.totalPoints); // 2do criterio (desempate): puntos totales
});
```

Después del `sort`, `players[0]` (el primero de la lista) es **siempre el mejor jugador**.

**¿Por qué se usa porcentaje y no puntos totales?**  
Si el Jugador A jugó 10 partidas con 25 pts y el Jugador B jugó 3 partidas con 9 pts:
- Por puntos totales: gana A (25 > 9) — injusto porque jugó más
- Por porcentaje: A tiene 83% y B tiene 100% — gana B porque fue más eficiente

### Etapa 2 — Animación de cálculo (en `_showBestPlayer`)

Al presionar "Ver Mejor Jugador de la Semana":

```dart
void _showBestPlayer() {
  setState(() { isCalculating = true; });   // muestra la pantalla de cálculo

  Future.delayed(const Duration(seconds: 3), () {  // espera 3 segundos
    if (mounted) {
      setState(() {
        isCalculating = false;
        showBestPlayer = true;              // cambia a la pantalla del ganador
      });
      _animationController.forward(from: 0.0); // dispara la animación de entrada
    }
  });
}
```

Durante esos 3 segundos se muestra `_buildCalculatingView()`: el ícono 🔍 que pulsa de 0.8x a 1.2x en loop continuo, y puntos `...` que se animan uno por uno usando `AnimatedBuilder`.

### Etapa 3 — Presentación del ganador (en `_buildBestPlayerView`)

```dart
final bestPlayer = players.first; // el primero del array ya ordenado = el mejor
```

El ganador se muestra dentro de un círculo dorado animado con dos transiciones simultáneas:

```dart
ScaleTransition(
  scale: _scaleAnimation,       // crece de 0.0 a 1.0 con efecto elástico (rebote)
  child: RotationTransition(
    turns: _rotationAnimation,  // rota de -0.1 a 0.0 (pequeño giro de entrada)
    child: Container(/* círculo dorado con nombre y puntos */),
  ),
)
```

La animación usa `Curves.elasticOut` — esto produce el efecto de "rebote" al aparecer, como si el círculo saltara hacia su tamaño final.

### Resumen visual del algoritmo

```
Formularios llenados
        ↓
_submitPlayers()
   ├── Convierte cada formulario a un objeto Player
   ├── Calcula pointsPercentage de cada uno
   └── Ordena la lista: mayor % primero
              ↓
        players[0] = GANADOR
              ↓
_showBestPlayer()
   ├── isCalculating = true  → pantalla de búsqueda 🔍 (3 segundos)
   └── Después de 3s:
       ├── showBestPlayer = true
       └── _animationController.forward() → círculo dorado aparece con rebote
```

---

## 8. Estructura de datos en Firebase Realtime Database

```
Firebase RTDB
├── Sexo
│   ├── Masculino: "M"
│   └── Femenino: "F"
├── Usuario
│   ├── usuario001
│   │   ├── nombre: "Elizabeth"
│   │   ├── primerApellido: "Jerez"
│   │   ├── segundoApellido: "Cerda"
│   │   ├── nombreUsuario: "ejerez@gmail.com"
│   │   ├── contraseña: "..."
│   │   ├── sexo: "F"
│   │   └── fechaNacimiento: "1997-05-18"
│   └── usuario002
│       └── ...
└── RegistroJugadores
    ├── -NxAbc123
    │   ├── nombre: "Juan"
    │   ├── victorias: 3
    │   ├── empates: 1
    │   └── derrotas: 0
    └── -NxDef456
        └── ...
```
