import 'package:flutter/material.dart';
import '../models/player_model.dart';
import '../services/database_service.dart';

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
