import 'package:english_words/english_words.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
// For database handling
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  final Database database;
  AppDatabase._(this.database);

  static Future<AppDatabase> open() async {
    final db = await openDatabase(
      join(await getDatabasesPath(), 'word_pair.db'),
      onCreate: (db, version) {
        return db.execute(
          'CREATE TABLE word(id INTEGER PRIMARY KEY AUTOINCREMENT, first TEXT, second TEXT)',
        );
      },
      version: 1,
    );
    return AppDatabase._(db);
  }

  Future<void> insertWord(WordPair word) async {
    // Insert the Dog into the correct table. You might also specify the
    // `conflictAlgorithm` to use in case the same dog is inserted twice.
    //
    // In this case, replace any previous data.
    await database.insert('word', {
      'first': word.first,
      'second': word.second,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteWord(WordPair word) async {
    await database.delete(
      'word',
      where: 'first = ? AND second = ?',
      whereArgs: [word.first, word.second],
    );
  }

  Future<List<WordPair>> getAllWords() async {
    final rows = await database.query('word');
    return rows
        .map((r) => WordPair(r['first'] as String, r['second'] as String))
        .toList();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final appDb = await AppDatabase.open();

  runApp(
    ChangeNotifierProvider(create: (_) => MyAppState(appDb), child: MyApp()),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Namer App',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.purple),
      ),
      home: MyHomePage(),
    );
  }
}

class MyAppState extends ChangeNotifier {
  final AppDatabase database;
  MyAppState(this.database) {
    _loadFavorites();
  }

  var current = WordPair.random();
  var favorites = <WordPair>[];

  void getNext() {
    current = WordPair.random();
    notifyListeners();
  }

  Future<void> _loadFavorites() async {
    final rows = await database.getAllWords();
    favorites = rows.map((r) => WordPair(r.first, r.second)).toList();
    notifyListeners();
  }

  Future<void> toggleFavorite() async {
    if (favorites.contains(current)) {
      favorites.remove(current);
      await database.deleteWord(current);
    } else {
      favorites.add(current);
      await database.insertWord(current);
    }
    notifyListeners();
  }
}

class MyHomePage extends StatefulWidget {
  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  var selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    Widget page;
    switch (selectedIndex) {
      case 0:
        page = GeneratorPage();
      case 1:
        page = FavoritePage();
      default:
        throw UnimplementedError('no widget for $selectedIndex');
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Scaffold(
          body: Row(
            children: [
              SafeArea(
                child: NavigationRail(
                  extended: constraints.maxWidth >= 600,
                  destinations: [
                    NavigationRailDestination(
                      icon: Icon(Icons.home),
                      label: Text('Home'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.favorite),
                      label: Text('Favorites'),
                    ),
                  ],
                  selectedIndex: selectedIndex,
                  onDestinationSelected: (value) {
                    setState(() {
                      selectedIndex = value;
                    });
                  },
                ),
              ),
              Expanded(
                child: Container(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: page,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class GeneratorPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();
    var pair = appState.current;

    IconData icon;
    if (appState.favorites.contains(pair)) {
      icon = Icons.favorite;
    } else {
      icon = Icons.favorite_border;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BigCard(pair: pair),
          SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  appState.toggleFavorite();
                },
                icon: Icon(icon),
                label: Text('Like'),
              ),
              SizedBox(width: 10),
              ElevatedButton(
                onPressed: () {
                  appState.getNext();
                },
                child: Text('Next'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ...

class FavoritePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    var appState = context.watch<MyAppState>();

    if (appState.favorites.isEmpty) {
      return Center(child: Text('No favorites yet.'));
    }

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'You have '
            '${appState.favorites.length} favorites:',
          ),
        ),
        ...appState.favorites.map(
          (pair) => Padding(
            padding: const EdgeInsets.all(20),
            child: Text(pair.asLowerCase),
          ),
        ),
      ],
    );
  }
}

class BigCard extends StatelessWidget {
  const BigCard({super.key, required this.pair});

  final WordPair pair;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final style = theme.textTheme.displayMedium!.copyWith(
      color: theme.colorScheme.onPrimary,
    );

    return Card(
      color: theme.colorScheme.primary,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20.0, 10.0, 20.0, 10.0),
        child: Text(
          pair.asLowerCase,
          style: style,
          semanticsLabel: "${pair.first} ${pair.second}",
        ),
      ),
    );
  }
}
