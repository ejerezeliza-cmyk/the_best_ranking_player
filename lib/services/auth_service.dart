import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import 'database_service.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  factory AuthService() {
    return _instance;
  }

  AuthService._internal();

  Future<(bool success, String message, UserModel? user)> registerUser({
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
      UserModel newUser = UserModel(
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

  Future<(bool success, String message, UserModel? user)> loginUser({
    required String username,
    required String password,
  }) async {
    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: username,
        password: password,
      );
      final uid = userCredential.user!.uid;

      final snapshot = await DatabaseService.db.ref('Usuario').get();
      if (snapshot.exists && snapshot.value != null) {
        final allUsers = Map<String, dynamic>.from(snapshot.value as Map);
        for (final entry in allUsers.entries) {
          final data = Map<String, dynamic>.from(entry.value as Map);
          if (data['nombreUsuario'] == username) {
            if (data['contraseña'].toString() != password) {
              await DatabaseService.db
                  .ref('Usuario/${entry.key}/contraseña')
                  .set(password);
            }
            final user = UserModel(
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
