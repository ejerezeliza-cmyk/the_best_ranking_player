import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: 'https://the-best-ranking-player-default-rtdb.firebaseio.com',
  ).setLoggingEnabled(true);
  runApp(const MyApp());
}

// Modelo de Usuario
class User {
  final String uid;
  final String email;
  final String firstName;
  final String lastName;
  final String? secondLastName;
  final String? sexo;
  final DateTime? fechaNacimiento;
  final DateTime createdAt;

  String get fullName => secondLastName != null && secondLastName!.isNotEmpty
      ? '$firstName $lastName $secondLastName'
      : '$firstName $lastName';

  User({
    required this.uid,
    required this.email,
    required this.firstName,
    required this.lastName,
    this.secondLastName,
    this.sexo,
    this.fechaNacimiento,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'secondLastName': secondLastName,
      'sexo': sexo,
      'fechaNacimiento': fechaNacimiento?.toIso8601String(),
      'createdAt': createdAt,
      'fullName': fullName,
    };
  }

  factory User.fromMap(Map<String, dynamic> map, String uid) {
    return User(
      uid: uid,
      email: map['email'] ?? '',
      firstName: map['firstName'] ?? '',
      lastName: map['lastName'] ?? '',
      secondLastName: map['secondLastName'],
      sexo: map['sexo'],
      fechaNacimiento: map['fechaNacimiento'] != null
          ? DateTime.tryParse(map['fechaNacimiento'])
          : null,
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
    );
  }
}


// Servicio para Realtime Database
class DatabaseService {
  static final FirebaseDatabase db = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL: 'https://the-best-ranking-player-default-rtdb.firebaseio.com',
  );

  static Future<Map<String, String>> getSexoOptions() async {
    try {
      final snapshot = await db.ref('Sexo').get();
      if (snapshot.exists && snapshot.value != null) {
        final data = Map<String, dynamic>.from(snapshot.value as Map);
        return data.map((key, value) => MapEntry(key, value.toString()));
      }
    } catch (e) {
      // fallback si falla la conexión
    }
    return {'Masculino': 'M', 'Femenino': 'F'};
  }
}

// Modelo de Jugador
class Player {
  final String name;
  final int wins;
  final int draws;
  final int losses;

  Player({
    required this.name,
    required this.wins,
    required this.draws,
    required this.losses,
  });

  // Calcular puntos: 3 por victoria, 2 por empate, 1 por derrota
  int get totalPoints => (wins * 3) + (draws * 2) + (losses * 1);

  // Total de juegos jugados
  int get totalGames => wins + draws + losses;

  // Porcentaje de puntaje respecto al máximo posible (ganar todos los juegos)
  double get pointsPercentage {
    final maxPoints = totalGames * 3;
    if (maxPoints == 0) {
      return 0.0;
    }
    return (totalPoints / maxPoints) * 100;
  }

  String get pointsPercentageString {
    return '${pointsPercentage.toStringAsFixed(1)}%';
  }
}

// Servicio de autenticación con Firebase
class AuthService {
  static final AuthService _instance = AuthService._internal();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  factory AuthService() {
    return _instance;
  }

  AuthService._internal();

  Future<(bool success, String message, User? user)> registerUser({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String? secondLastName,
    String? sexo,
    DateTime? fechaNacimiento,
  }) async {
    // ignore: avoid_print
    print('========== [REGISTRO] INICIO ==========');
    // ignore: avoid_print
    print('[PASO 1] Datos recibidos:');
    // ignore: avoid_print
    print('  email        = "$email"');
    // ignore: avoid_print
    print('  password     = "${password.isEmpty ? "(vacío)" : "(${password.length} chars)"}"');
    // ignore: avoid_print
    print('  firstName    = "$firstName"');
    // ignore: avoid_print
    print('  lastName     = "$lastName"');
    // ignore: avoid_print
    print('  secondLast   = "${secondLastName ?? "(null)"}"');
    // ignore: avoid_print
    print('  sexo         = "${sexo ?? "(null)"}"');
    // ignore: avoid_print
    print('  fechaNac     = "${fechaNacimiento?.toIso8601String() ?? "(null)"}"');

    try {
      // ignore: avoid_print
      print('[PASO 2] Intentando crear usuario en Firebase Auth...');
      UserCredential userCredential = await _auth
          .createUserWithEmailAndPassword(email: email, password: password);
      final uid = userCredential.user!.uid;
      // ignore: avoid_print
      print('[PASO 2] OK - UID: $uid');

      // ignore: avoid_print
      print('[PASO 3] Leyendo nodo "Usuario" en RTDB...');
      final usersSnapshot = await DatabaseService.db.ref('Usuario').get();
      int count = 1;
      if (usersSnapshot.exists && usersSnapshot.value != null) {
        final data = Map<String, dynamic>.from(usersSnapshot.value as Map);
        count = data.length + 1;
        // ignore: avoid_print
        print('[PASO 3] OK - Usuarios existentes: ${data.length}, nuevo count: $count');
      } else {
        // ignore: avoid_print
        print('[PASO 3] OK - Nodo vacío, count: 1');
      }
      final userKey = 'usuario${count.toString().padLeft(3, '0')}';
      // ignore: avoid_print
      print('[PASO 3] Clave generada: "$userKey"');

      // ignore: avoid_print
      print('[PASO 4] Formateando fecha de nacimiento...');
      String fechaStr = '';
      if (fechaNacimiento != null) {
        fechaStr =
            '${fechaNacimiento.year}-${fechaNacimiento.month.toString().padLeft(2, '0')}-${fechaNacimiento.day.toString().padLeft(2, '0')}';
      }
      // ignore: avoid_print
      print('[PASO 4] OK - fechaStr: "$fechaStr"');

      // ignore: avoid_print
      print('[PASO 5] Escribiendo en RTDB -> Usuario/$userKey ...');
      final dataToSave = {
        'contraseña': password,
        'fechaNacimiento': fechaStr,
        'nombre': firstName,
        'nombreUsuario': email,
        'primerApellido': lastName,
        'segundoApellido': secondLastName ?? '',
        'sexo': sexo ?? '',
      };
      // ignore: avoid_print
      print('[PASO 5] Datos a guardar: $dataToSave');
      await DatabaseService.db.ref('Usuario/$userKey').set(dataToSave);
      // ignore: avoid_print
      print('[PASO 5] OK - Usuario guardado en RTDB correctamente.');

      // ignore: avoid_print
      print('[PASO 6] Creando objeto User local...');
      User newUser = User(
        uid: uid,
        email: email,
        firstName: firstName,
        lastName: lastName,
        secondLastName: secondLastName,
        sexo: sexo,
        fechaNacimiento: fechaNacimiento,
        createdAt: DateTime.now(),
      );
      // ignore: avoid_print
      print('[PASO 6] OK - Registro completado exitosamente.');
      // ignore: avoid_print
      print('========== [REGISTRO] FIN ==========');

      return (true, 'Registro exitoso', newUser);
    } on FirebaseAuthException catch (e) {
      // ignore: avoid_print
      print('[ERROR FirebaseAuthException] code: "${e.code}" | message: "${e.message}"');
      String message = 'Error al registrar';
      if (e.code == 'weak-password') {
        message = 'La contraseña es demasiado débil';
      } else if (e.code == 'email-already-in-use') {
        message = 'Este correo ya está registrado';
      } else if (e.code == 'invalid-email') {
        message = 'El correo no es válido';
      } else if (e.code == 'operation-not-allowed') {
        message = 'El registro con email/contraseña no está habilitado en Firebase';
      }
      return (false, message, null);
    } catch (e, stackTrace) {
      // ignore: avoid_print
      print('[ERROR catch genérico] tipo: ${e.runtimeType}');
      // ignore: avoid_print
      print('[ERROR catch genérico] error: $e');
      // ignore: avoid_print
      print('[ERROR catch genérico] stackTrace: $stackTrace');
      return (false, 'Error al registrar: ${e.toString()}', null);
    }
  }

  Future<(bool success, String message, User? user)> loginUser({
    required String username,
    required String password,
  }) async {
    try {
      // Autenticar con Firebase Auth (soporta contraseñas reseteadas)
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: username,
        password: password,
      );
      final uid = userCredential.user!.uid;

      // Buscar datos del usuario en RTDB
      final snapshot = await DatabaseService.db.ref('Usuario').get();
      if (snapshot.exists && snapshot.value != null) {
        final allUsers = Map<String, dynamic>.from(snapshot.value as Map);
        for (final entry in allUsers.entries) {
          final data = Map<String, dynamic>.from(entry.value as Map);
          if (data['nombreUsuario'] == username) {
            // Sincronizar contraseña en RTDB si cambió
            if (data['contraseña'].toString() != password) {
              await DatabaseService.db
                  .ref('Usuario/${entry.key}/contraseña')
                  .set(password);
            }
            final user = User(
              uid: uid,
              email: data['nombreUsuario'] ?? username,
              firstName: data['nombre'] ?? '',
              lastName: data['primerApellido'] ?? '',
              secondLastName: data['segundoApellido'],
              sexo: data['sexo'],
              fechaNacimiento: data['fechaNacimiento'] != null &&
                      (data['fechaNacimiento'] as String).isNotEmpty
                  ? DateTime.tryParse(data['fechaNacimiento'])
                  : null,
              createdAt: DateTime.now(),
            );
            return (true, 'Inicio de sesión exitoso', user);
          }
        }
      }
      return (false, 'Usuario no encontrado', null);
    } on FirebaseAuthException catch (e) {
      String message = 'Error al iniciar sesión';
      if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
        message = 'Usuario o contraseña incorrectos';
      } else if (e.code == 'wrong-password') {
        message = 'Contraseña incorrecta';
      } else if (e.code == 'invalid-email') {
        message = 'El correo no es válido';
      } else if (e.code == 'user-disabled') {
        message = 'Esta cuenta ha sido deshabilitada';
      }
      return (false, message, null);
    } catch (e) {
      return (false, 'Error: ${e.toString()}', null);
    }
  }

  Future<(bool success, String message)> resetPassword(String email) async {
    try {
      // Verificar que el usuario existe en RTDB
      final snapshot = await DatabaseService.db.ref('Usuario').get();
      bool foundInRTDB = false;
      if (snapshot.exists && snapshot.value != null) {
        final allUsers = Map<String, dynamic>.from(snapshot.value as Map);
        for (final entry in allUsers.entries) {
          final data = Map<String, dynamic>.from(entry.value as Map);
          if (data['nombreUsuario'] == email) {
            foundInRTDB = true;
            break;
          }
        }
      }

      if (!foundInRTDB) {
        return (false, 'No hay cuenta registrada con este correo');
      }

      // Enviar correo de recuperación via Firebase Auth
      await _auth.sendPasswordResetEmail(email: email);
      return (true, 'Correo de recuperación enviado a $email');
    } on FirebaseAuthException catch (e) {
      String message = 'Error al enviar el correo';
      if (e.code == 'user-not-found') {
        message = 'No hay cuenta registrada con este correo';
      } else if (e.code == 'invalid-email') {
        message = 'El correo no es válido';
      }
      return (false, message);
    } catch (e) {
      return (false, 'Error: ${e.toString()}');
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'The Best Ranking Player',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const AuthScreen(),
    );
  }
}

// Pantalla de Autenticación
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() {
    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Por favor, completa todos los campos';
        _isLoading = false;
      });
      return;
    }

    _authService.loginUser(username: username, password: password).then((result) {
      if (mounted) {
        if (result.$1) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => HomeScreen(user: result.$3!),
            ),
          );
        } else {
          setState(() {
            _errorMessage = result.$2;
            _isLoading = false;
          });
          _passwordController.clear();
        }
      }
    });
  }

  void _demoLogin() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final demoUser = User(
      uid: 'demo_user_${DateTime.now().millisecondsSinceEpoch}',
      email: 'demo@example.com',
      firstName: 'Usuario',
      lastName: 'Demo',
      secondLastName: null,
      createdAt: DateTime.now(),
    );

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => HomeScreen(user: demoUser)),
      );
    }
  }

  void _goToRegister() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (context) => const RegisterScreen()));
  }

  void _goToForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ForgotPasswordScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.deepPurple.shade900, Colors.deepPurple.shade400],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.sports_score, size: 80, color: Colors.white),
                    const SizedBox(height: 24),
                    const Text(
                      'The Best Ranking Player',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Inicia sesión para continuar',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const SizedBox(height: 48),
                  TextField(
                    controller: _usernameController,
                    keyboardType: TextInputType.text,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Nombre de usuario',
                      prefixIcon: const Icon(Icons.person),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.deepPurple,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(
                                Colors.deepPurple,
                              ),
                            ),
                          )
                        : const Text(
                            'Iniciar Sesión',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _demoLogin,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Entrar como Demo (Sin credenciales)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: _goToForgotPassword,
                      child: const Text(
                        '¿Olvidaste tu contraseña?',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: GestureDetector(
                      onTap: _goToRegister,
                      child: RichText(
                        text: TextSpan(
                          text: '¿No tienes cuenta? ',
                          style: const TextStyle(color: Colors.white70),
                          children: [
                            TextSpan(
                              text: 'Registrate aquí',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

// Pantalla de Registro
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _secondLastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;
  String? _successMessage;
  String? _selectedSexo;
  Map<String, String> _sexoOptions = {};
  bool _loadingSexo = true;
  DateTime? _fechaNacimiento;

  @override
  void initState() {
    super.initState();
    DatabaseService.getSexoOptions().then((options) {
      if (mounted) {
        setState(() {
          _sexoOptions = options;
          _loadingSexo = false;
        });
      }
    });
  }

  Future<void> _selectFechaNacimiento() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
      helpText: 'Selecciona tu fecha de nacimiento',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) {
      setState(() {
        _fechaNacimiento = picked;
      });
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _secondLastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _register() {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _isLoading = true;
    });

    String firstName = _firstNameController.text.trim();
    String lastName = _lastNameController.text.trim();
    String secondLastName = _secondLastNameController.text.trim();
    String email = _emailController.text.trim();
    String password = _passwordController.text;
    String confirmPassword = _confirmPasswordController.text;

    if (firstName.isEmpty ||
        lastName.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      setState(() {
        _errorMessage = 'Por favor, completa todos los campos obligatorios';
        _isLoading = false;
      });
      return;
    }

    if (!_isValidName(firstName)) {
      setState(() {
        _errorMessage =
            'El nombre debe contener solo letras y tener al menos 2 caracteres';
        _isLoading = false;
      });
      return;
    }

    if (!_isValidName(lastName)) {
      setState(() {
        _errorMessage =
            'El apellido debe contener solo letras y tener al menos 2 caracteres';
        _isLoading = false;
      });
      return;
    }

    if (secondLastName.isNotEmpty && !_isValidName(secondLastName)) {
      setState(() {
        _errorMessage =
            'El segundo apellido debe contener solo letras y tener al menos 2 caracteres';
        _isLoading = false;
      });
      return;
    }

    if (_selectedSexo == null) {
      setState(() {
        _errorMessage = 'Por favor, selecciona el sexo';
        _isLoading = false;
      });
      return;
    }

    if (_fechaNacimiento == null) {
      setState(() {
        _errorMessage = 'Por favor, selecciona tu fecha de nacimiento';
        _isLoading = false;
      });
      return;
    }

    if (!_isValidEmail(email)) {
      setState(() {
        _errorMessage =
            'Por favor, ingresa un correo válido (ej: usuario@ejemplo.com)';
        _isLoading = false;
      });
      return;
    }

    if (password.length < 6) {
      setState(() {
        _errorMessage = 'La contraseña debe tener al menos 6 caracteres';
        _isLoading = false;
      });
      return;
    }

    if (!_isStrongPassword(password)) {
      setState(() {
        _errorMessage = 'La contraseña debe contener letras y números';
        _isLoading = false;
      });
      return;
    }

    if (password != confirmPassword) {
      setState(() {
        _errorMessage = 'Las contraseñas no coinciden';
        _isLoading = false;
      });
      return;
    }

    _authService
        .registerUser(
          email: email,
          password: password,
          firstName: firstName,
          lastName: lastName,
          secondLastName: secondLastName.isNotEmpty ? secondLastName : null,
          sexo: _selectedSexo,
          fechaNacimiento: _fechaNacimiento,
        )
        .then((result) {
          if (mounted) {
            if (result.$1) {
              setState(() {
                _successMessage = '¡Registro exitoso! Redirigiendo al login...';
                _isLoading = false;
              });

              Future.delayed(const Duration(seconds: 2), () {
                if (mounted) {
                  Navigator.of(context).pop();
                }
              });
            } else {
              setState(() {
                _errorMessage = result.$2;
                _isLoading = false;
              });
            }
          }
        });
  }

  bool _isValidName(String name) {
    if (name.length < 2) return false;
    final nameRegex = RegExp(r'^[a-zA-ZáéíóúÁÉÍÓÚñÑ\s]+$');
    return nameRegex.hasMatch(name);
  }

  bool _isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    return emailRegex.hasMatch(email);
  }

  bool _isStrongPassword(String password) {
    final hasLetters = RegExp(r'[a-zA-Z]').hasMatch(password);
    final hasNumbers = RegExp(r'[0-9]').hasMatch(password);
    return hasLetters && hasNumbers;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.deepPurple.shade900, Colors.deepPurple.shade400],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.sports_score, size: 80, color: Colors.white),
                    const SizedBox(height: 24),
                    const Text(
                      'Crear Cuenta',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Únete a The Best Ranking Player',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const SizedBox(height: 48),
                  TextField(
                    controller: _firstNameController,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Nombre *',
                      prefixIcon: const Icon(Icons.person),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _lastNameController,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Primer Apellido *',
                      prefixIcon: const Icon(Icons.person),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _secondLastNameController,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Segundo Apellido (Opcional)',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _loadingSexo
                      ? Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _selectedSexo,
                              hint: const Row(
                                children: [
                                  Icon(Icons.wc, color: Colors.grey),
                                  SizedBox(width: 12),
                                  Text('Sexo *', style: TextStyle(color: Colors.grey)),
                                ],
                              ),
                              items: _sexoOptions.entries.map((entry) {
                                return DropdownMenuItem<String>(
                                  value: entry.value,
                                  child: Row(
                                    children: [
                                      const Icon(Icons.wc, color: Colors.grey),
                                      const SizedBox(width: 12),
                                      Text(entry.key),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedSexo = value;
                                });
                              },
                            ),
                          ),
                        ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _selectFechaNacimiento,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, color: Colors.grey),
                          const SizedBox(width: 12),
                          Text(
                            _fechaNacimiento == null
                                ? 'Fecha de nacimiento *'
                                : '${_fechaNacimiento!.day.toString().padLeft(2, '0')}/${_fechaNacimiento!.month.toString().padLeft(2, '0')}/${_fechaNacimiento!.year}',
                            style: TextStyle(
                              fontSize: 16,
                              color: _fechaNacimiento == null
                                  ? Colors.grey
                                  : Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Correo electrónico *',
                      prefixIcon: const Icon(Icons.email),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText:
                          'Contraseña (mín. 6 caracteres, letras y números) *',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Confirmar contraseña *',
                      prefixIcon: const Icon(Icons.lock),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscureConfirmPassword = !_obscureConfirmPassword;
                          });
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  if (_successMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _successMessage!,
                          style: TextStyle(
                            color: Colors.green.shade900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.deepPurple,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(
                                Colors.deepPurple,
                              ),
                            ),
                          )
                        : const Text(
                            'Registrarse',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: RichText(
                        text: TextSpan(
                          text: '¿Ya tienes cuenta? ',
                          style: const TextStyle(color: Colors.white70),
                          children: [
                            TextSpan(
                              text: 'Inicia sesión',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

// Pantalla de Recuperación de Contraseña
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _authService = AuthService();
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _sendResetEmail() {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _isLoading = true;
    });

    String email = _emailController.text.trim();

    if (email.isEmpty) {
      setState(() {
        _errorMessage = 'Por favor, ingresa tu correo electrónico';
        _isLoading = false;
      });
      return;
    }

    if (!_isValidEmail(email)) {
      setState(() {
        _errorMessage = 'Por favor, ingresa un correo válido';
        _isLoading = false;
      });
      return;
    }

    _authService.resetPassword(email).then((result) {
      if (mounted) {
        if (result.$1) {
          setState(() {
            _successMessage = result.$2;
            _isLoading = false;
          });
          _emailController.clear();

          Future.delayed(const Duration(seconds: 3), () {
            if (mounted) {
              Navigator.of(context).pop();
            }
          });
        } else {
          setState(() {
            _errorMessage = result.$2;
            _isLoading = false;
          });
        }
      }
    });
  }

  bool _isValidEmail(String email) {
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    return emailRegex.hasMatch(email);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.deepPurple.shade900, Colors.deepPurple.shade400],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.lock_reset, size: 80, color: Colors.white),
                    const SizedBox(height: 24),
                    const Text(
                      'Recuperar Contraseña',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ingresa tu correo para recibir instrucciones',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const SizedBox(height: 48),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: 'Correo electrónico',
                      prefixIcon: const Icon(Icons.email),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  if (_successMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _successMessage!,
                          style: TextStyle(
                            color: Colors.green.shade900,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _sendResetEmail,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.deepPurple,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation(
                                Colors.deepPurple,
                              ),
                            ),
                          )
                        : const Text(
                            'Enviar Correo de Recuperación',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Volver al inicio de sesión',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

// Pantalla Principal (Dashboard)
class HomeScreen extends StatefulWidget {
  final User user;

  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();

  void _logout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => const AuthScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('The Best Ranking Player'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Center(
              child: Text(
                widget.user.email,
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.deepPurple.shade900, Colors.deepPurple.shade400],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                    elevation: 8,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Text(
                            '¡Bienvenido!',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.user.fullName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: Colors.deepPurple,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Selecciona tu modo de juego',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 48),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PlayerRegistrationScreen(
                          gameMode: 'CaraACara',
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 8,
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.people, size: 48),
                        SizedBox(height: 16),
                        Text(
                          'Modo Cara a Cara',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Juega frente a frente contra otro jugador',
                          style: TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PlayerRegistrationScreen(
                          gameMode: 'AtaqueEnfrentado',
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 8,
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.shield, size: 48),
                        SizedBox(height: 16),
                        Text(
                          'Modo Ataque Enfrentado',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Desafía a otros jugadores en modo ataque',
                          style: TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 48),
                  ElevatedButton(
                    onPressed: _logout,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Cerrar Sesión',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}

// Pantalla de Registro de Jugadores
class PlayerRegistrationScreen extends StatefulWidget {
  final String gameMode;

  const PlayerRegistrationScreen({super.key, required this.gameMode});

  @override
  State<PlayerRegistrationScreen> createState() =>
      _PlayerRegistrationScreenState();
}

class _PlayerRegistrationScreenState extends State<PlayerRegistrationScreen>
    with TickerProviderStateMixin {
  int? numberOfPlayers;
  List<Map<String, dynamic>> playerForms = [];
  bool showRanking = false;
  bool showBestPlayer = false;
  bool isCalculating = false;
  List<Player> players = [];
  late AnimationController _animationController;
  late AnimationController _calculatingController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    _calculatingController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _calculatingController.repeat();

    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );

    _rotationAnimation = Tween<double>(begin: -0.1, end: 0.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    _calculatingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.gameMode == 'CaraACara' ? 'Cara a Cara' : 'Ataque Enfrentado'} - Registro de Jugadores',
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.deepPurple.shade900, Colors.deepPurple.shade400],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: isCalculating
                    ? _buildCalculatingView()
                    : (showBestPlayer
                          ? _buildBestPlayerView()
                          : (showRanking
                                ? _buildRankingView()
                                : _buildRegistrationView())),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegistrationView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (numberOfPlayers == null)
          Column(
            children: [
              const Text(
                '¿Cuántos jugadores deseas registrar?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ...List.generate(6, (index) {
                final num = index + 1;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.8,
                      child: ElevatedButton(
                        onPressed: () => setState(() {
                          numberOfPlayers = num;
                          playerForms = List.generate(
                            num,
                            (i) => {
                              'name': TextEditingController(),
                              'wins': TextEditingController(),
                              'draws': TextEditingController(),
                              'losses': TextEditingController(),
                            },
                          );
                        }),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          '$num Jugador${num > 1 ? 'es' : ''}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Registra los datos de los $numberOfPlayers jugador${numberOfPlayers! > 1 ? 'es' : ''}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ...List.generate(numberOfPlayers!, (index) {
                return _buildPlayerForm(index);
              }),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _submitPlayers,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Ver Ranking',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => setState(() {
                  numberOfPlayers = null;
                  playerForms.clear();
                }),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Cambiar cantidad de jugadores',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildPlayerForm(int index) {
    final form = playerForms[index];
    return Card(
      elevation: 4,
      margin: const EdgeInsets.symmetric(vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jugador ${index + 1}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.deepPurple,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: form['name'],
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                hintText: 'Nombre del jugador',
                prefixIcon: const Icon(Icons.person),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (ctx, box) {
                final showIcon = box.maxWidth >= 300;
                return Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: form['wins'],
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          hintText: 'Victorias',
                          prefixIcon: showIcon ? const Icon(Icons.emoji_events) : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: form['draws'],
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          hintText: 'Empates',
                          prefixIcon: showIcon ? const Icon(Icons.handshake) : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: form['losses'],
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          hintText: 'Derrotas',
                          prefixIcon: showIcon ? const Icon(Icons.close) : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _registrarJugadorIndividual(index),
                icon: const Icon(Icons.save),
                label: const Text(
                  'Registrar Jugador',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRankingView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Ranking - ${widget.gameMode == 'CaraACara' ? 'Cara a Cara' : 'Ataque Enfrentado'}',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ...List.generate(players.length, (index) {
          final player = players[index];
          return Card(
            elevation: 4,
            margin: const EdgeInsets.symmetric(vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: index == 0
                                  ? Colors.amber
                                  : index == 1
                                  ? Colors.grey[400]
                                  : index == 2
                                  ? Colors.orange[300]
                                  : Colors.blue,
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Center(
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Text(
                            player.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepPurple,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${player.totalPoints} pts (${player.pointsPercentageString})',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatCard(
                        'Victorias',
                        player.wins.toString(),
                        Colors.green,
                      ),
                      _buildStatCard(
                        'Empates',
                        player.draws.toString(),
                        Colors.orange,
                      ),
                      _buildStatCard(
                        'Derrotas',
                        player.losses.toString(),
                        Colors.red,
                      ),
                      _buildStatCard(
                        'Juegos',
                        player.totalGames.toString(),
                        Colors.blue,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _showBestPlayer,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.amber,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Ver Mejor Jugador de la Semana',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () => setState(() {
            numberOfPlayers = null;
            playerForms.clear();
            showRanking = false;
            players.clear();
          }),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.deepPurple,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Registrar nuevos jugadores',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Volver',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildBestPlayerView() {
    if (players.isEmpty) {
      return const Center(child: Text('No hay jugadores registrados'));
    }

    final sw = MediaQuery.of(context).size.width;
    final circleSize = (sw * 0.7).clamp(160.0, 280.0);
    final isSmall = sw < 400;
    final bestPlayer = players.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: isSmall ? 20 : 40),
        Text(
          '🏆 Mejor Jugador de la Semana 🏆',
          style: TextStyle(
            fontSize: isSmall ? 20 : 28,
            fontWeight: FontWeight.bold,
            color: Colors.amber,
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: isSmall ? 30 : 60),
        Center(
          child: ScaleTransition(
            scale: _scaleAnimation,
            child: RotationTransition(
              turns: _rotationAnimation,
              child: Container(
                width: circleSize,
                height: circleSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.amber.shade300, Colors.amber.shade800],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withOpacity(0.8),
                      blurRadius: 30,
                      spreadRadius: 10,
                    ),
                  ],
                ),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(circleSize * 0.08),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('👑', style: TextStyle(fontSize: isSmall ? 48 : 72)),
                        SizedBox(height: isSmall ? 8 : 16),
                        Text(
                          bestPlayer.name,
                          style: TextStyle(
                            fontSize: isSmall ? 16 : 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: isSmall ? 6 : 12),
                        Text(
                          '${bestPlayer.totalPoints} pts\n(${bestPlayer.pointsPercentageString})',
                          style: TextStyle(
                            fontSize: isSmall ? 12 : 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 40),
        Card(
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Es el ',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple,
                        ),
                      ),
                      TextSpan(
                        text: 'mejor jugador de la semana',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatCard(
                      'Victorias',
                      bestPlayer.wins.toString(),
                      Colors.green,
                    ),
                    _buildStatCard(
                      'Empates',
                      bestPlayer.draws.toString(),
                      Colors.orange,
                    ),
                    _buildStatCard(
                      'Derrotas',
                      bestPlayer.losses.toString(),
                      Colors.red,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 40),
        ElevatedButton(
          onPressed: () => setState(() {
            showBestPlayer = false;
            isCalculating = false;
          }),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.deepPurple,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Volver al Ranking',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () => setState(() {
            numberOfPlayers = null;
            playerForms.clear();
            showRanking = false;
            showBestPlayer = false;
            isCalculating = false;
            players.clear();
          }),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.deepPurple,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Registrar nuevos jugadores',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () => Navigator.pop(context),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            backgroundColor: Colors.red,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Volver',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  void _showBestPlayer() {
    if (players.isEmpty) return;

    setState(() {
      isCalculating = true;
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          isCalculating = false;
          showBestPlayer = true;
        });
        _animationController.forward(from: 0.0);
      }
    });
  }

  Widget _buildCalculatingView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 100),
          ScaleTransition(
            scale: Tween<double>(
              begin: 0.8,
              end: 1.2,
            ).animate(_calculatingController),
            child: const Text('🔍', style: TextStyle(fontSize: 80)),
          ),
          const SizedBox(height: 40),
          const Text(
            'Calculando al mejor',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const Text(
            'jugador de la semana',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),
          AnimatedBuilder(
            animation: _calculatingController,
            builder: (context, child) {
              int dots = ((_calculatingController.value * 3).floor() % 3) + 1;
              return Text(
                '.' * dots,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  void _submitPlayers() {
    for (var form in playerForms) {
      if (form['name'].text.isEmpty ||
          form['wins'].text.isEmpty ||
          form['draws'].text.isEmpty ||
          form['losses'].text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Por favor completa todos los campos'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
    }

    players = playerForms.map((form) {
      return Player(
        name: form['name'].text,
        wins: int.parse(form['wins'].text),
        draws: int.parse(form['draws'].text),
        losses: int.parse(form['losses'].text),
      );
    }).toList();

    players.sort((a, b) {
      final pctCompare = b.pointsPercentage.compareTo(a.pointsPercentage);
      if (pctCompare != 0) return pctCompare;
      return b.totalPoints.compareTo(a.totalPoints);
    });

    // Guardar jugadores en RTDB bajo "RegistroJugadores"
    _guardarJugadoresEnRTDB();

    setState(() {
      showRanking = true;
    });
  }

  Future<void> _registrarJugadorIndividual(int index) async {
    final form = playerForms[index];
    if (form['name'].text.isEmpty ||
        form['wins'].text.isEmpty ||
        form['draws'].text.isEmpty ||
        form['losses'].text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor completa todos los campos del jugador'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    try {
      final ref = DatabaseService.db.ref('RegistroJugadores');
      await ref.push().set({
        'nombre': form['name'].text,
        'victorias': int.parse(form['wins'].text),
        'empates': int.parse(form['draws'].text),
        'derrotas': int.parse(form['losses'].text),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Jugador "${form['name'].text}" registrado correctamente'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al registrar: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _guardarJugadoresEnRTDB() async {
    try {
      final ref = DatabaseService.db.ref('RegistroJugadores');
      // ignore: avoid_print
      print('--- GUARDANDO JUGADORES EN RTDB ---');
      for (final player in players) {
        final nuevoRegistro = ref.push();
        await nuevoRegistro.set({
          'nombre': player.name,
          'victorias': player.wins,
          'empates': player.draws,
          'derrotas': player.losses,
        });
        // ignore: avoid_print
        print('Jugador guardado: ${player.name} | V:${player.wins} E:${player.draws} D:${player.losses}');
      }
      // ignore: avoid_print
      print('Todos los jugadores guardados correctamente.');
    } catch (e) {
      // ignore: avoid_print
      print('Error al guardar jugadores: $e');
    }
  }
}
