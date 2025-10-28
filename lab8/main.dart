// Lab8
// Madina Bahriddinova
// Student id: 220155

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final dark = prefs.getBool('dark_mode') ?? false;
  runApp(MyApp(initialDarkMode: dark));
}

class MyApp extends StatefulWidget {
  final bool initialDarkMode;
  const MyApp({Key? key, required this.initialDarkMode}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _dark = false;
  double _fontSize = 14.0;

  @override
  void initState() {
    super.initState();
    _dark = widget.initialDarkMode;
    _loadFontSize();
  }

  Future<void> _loadFontSize() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      _fontSize = p.getDouble('font_size') ?? 14.0;
    });
  }

  void _toggleDark(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark_mode', value);
    setState(() => _dark = value);
  }

  void _setFontSize(double size) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble('font_size', size);
    setState(() => _fontSize = size);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Persistence Demo',
      theme: ThemeData(
        brightness: _dark ? Brightness.dark : Brightness.light,
        textTheme: Theme.of(context).textTheme.apply(fontSizeFactor: _fontSize/14.0),
      ),
      routes: {
        '/': (context) => HomeScreen(
              onToggleDark: _toggleDark,
              dark: _dark,
              fontSize: _fontSize,
              onFontSizeChanged: _setFontSize,
            ),
        '/note_detail': (context) => NoteDetailScreen(),
      },
    );
  }
}

class HomeScreen extends StatefulWidget {
  final void Function(bool) onToggleDark;
  final bool dark;
  final double fontSize;
  final void Function(double) onFontSizeChanged;

  const HomeScreen({Key? key, required this.onToggleDark, required this.dark, required this.fontSize, required this.onFontSizeChanged}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Persistence Demo'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [Tab(text: 'SharedPrefs'), Tab(text: 'SQLite'), Tab(text: 'File'), Tab(text: 'Settings')],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [SharedPrefsScreen(), NotesListScreen(), FileStorageScreen(), SettingsScreen(onToggleDark: widget.onToggleDark, dark: widget.dark, fontSize: widget.fontSize, onFontSizeChanged: widget.onFontSizeChanged)],
      ),
    );
  }
}

// -------------------- SharedPreferences Screen --------------------
class SharedPrefsScreen extends StatefulWidget {
  @override
  State<SharedPrefsScreen> createState() => _SharedPrefsScreenState();
}

class _SharedPrefsScreenState extends State<SharedPrefsScreen> {
  final TextEditingController _usernameCtrl = TextEditingController();
  int _counter = 0;
  bool _dark = false;
  String _savedUsername = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final p = await SharedPreferences.getInstance();
    setState(() {
      _savedUsername = p.getString('username') ?? '';
      _counter = p.getInt('counter') ?? 0;
      _dark = p.getBool('dark_mode') ?? false;
    });
  }

  Future<void> _saveUsername() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('username', _usernameCtrl.text);
    setState(() => _savedUsername = _usernameCtrl.text);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Username saved')));
  }

  Future<void> _incrementCounter() async {
    final p = await SharedPreferences.getInstance();
    _counter++;
    await p.setInt('counter', _counter);
    setState(() {});
  }

  Future<void> _toggleDark(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark_mode', value);
    setState(() => _dark = value);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: ListView(
        children: [
          Text('Saved username: $_savedUsername'),
          TextField(controller: _usernameCtrl, decoration: InputDecoration(labelText: 'Enter username')),
          SizedBox(height: 8),
          ElevatedButton(onPressed: _saveUsername, child: Text('Save')),
          Divider(),
          Text('Persistent Counter: $_counter'),
          Row(children: [ElevatedButton(onPressed: _incrementCounter, child: Text('Increment'))]),
          Divider(),
          Row(
            children: [Text('Dark mode (saved):'), Switch(value: _dark, onChanged: _toggleDark)],
          ),
        ],
      ),
    );
  }
}

// -------------------- SQLite Notes --------------------
class Note {
  int? id;
  String title;
  String content;
  Note({this.id, required this.title, required this.content});

  Map<String, dynamic> toMap() => {'id': id, 'title': title, 'content': content};

  static Note fromMap(Map<String, dynamic> m) => Note(id: m['id'] as int?, title: m['title'] as String, content: m['content'] as String);
}

class NotesDatabase {
  static final NotesDatabase instance = NotesDatabase._init();
  static Database? _database;
  NotesDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('notes.db');
    return _database!;
  }

  Future<Database> _initDB(String fileName) async {
    final docs = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docs.path, fileName);
    return await openDatabase(dbPath, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE notes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT,
        content TEXT
      )
    ''');
  }

  Future<Note> create(Note note) async {
    final db = await instance.database;
    final id = await db.insert('notes', note.toMap());
    note.id = id;
    return note;
  }

  Future<List<Note>> readAll() async {
    final db = await instance.database;
    final result = await db.query('notes', orderBy: 'id DESC');
    return result.map((e) => Note.fromMap(e)).toList();
  }

  Future<int> update(Note note) async {
    final db = await instance.database;
    return await db.update('notes', note.toMap(), where: 'id = ?', whereArgs: [note.id]);
  }

  Future<int> delete(int id) async {
    final db = await instance.database;
    return await db.delete('notes', where: 'id = ?', whereArgs: [id]);
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}

class NotesListScreen extends StatefulWidget {
  @override
  State<NotesListScreen> createState() => _NotesListScreenState();
}

class _NotesListScreenState extends State<NotesListScreen> {
  List<Note> _notes = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    _notes = await NotesDatabase.instance.readAll();
    setState(() => _loading = false);
  }

  Future<void> _addDummy() async {
    final n = Note(title: 'Untitled ${DateTime.now().millisecondsSinceEpoch}', content: 'This is a dummy note.');
    await NotesDatabase.instance.create(n);
    await _refresh();
  }

  Future<void> _delete(Note note) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: Text('Delete'), content: Text('Delete this note?'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel')), TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Delete'))]));
    if (ok == true) {
      await NotesDatabase.instance.delete(note.id!);
      await _refresh();
    }
  }

  void _openDetail({Note? note}) async {
    // pass note via arguments
    final res = await Navigator.pushNamed(context, '/note_detail', arguments: note);
    if (res == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading ? Center(child: CircularProgressIndicator()) : ListView.builder(itemCount: _notes.length, itemBuilder: (context, idx) {
        final n = _notes[idx];
        return ListTile(
          title: Text(n.title),
          subtitle: Text(n.content, maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => _openDetail(note: n),
          trailing: IconButton(icon: Icon(Icons.delete), onPressed: () => _delete(n)),
        );
      }),
      floatingActionButton: Column(mainAxisSize: MainAxisSize.min, children: [FloatingActionButton.extended(label: Text('Add Dummy'), icon: Icon(Icons.add), onPressed: _addDummy), SizedBox(height: 8), FloatingActionButton(child: Icon(Icons.refresh), onPressed: _refresh)]),
    );
  }
}

class NoteDetailScreen extends StatefulWidget {
  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  final _titleCtrl = TextEditingController();
  final _contentCtrl = TextEditingController();
  Note? _note;
  bool _isNew = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final arg = ModalRoute.of(context)!.settings.arguments;
    if (arg != null && arg is Note) {
      _note = arg;
      _titleCtrl.text = _note!.title;
      _contentCtrl.text = _note!.content;
      _isNew = false;
    }
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final content = _contentCtrl.text.trim();
    if (title.isEmpty && content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Enter title or content')));
      return;
    }
    if (_isNew) {
      final n = Note(title: title.isEmpty ? 'Untitled' : title, content: content);
      await NotesDatabase.instance.create(n);
    } else {
      _note!.title = title;
      _note!.content = content;
      await NotesDatabase.instance.update(_note!);
    }
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (_note == null || _note!.id == null) return;
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: Text('Delete'), content: Text('Delete this note?'), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Cancel')), TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Delete'))]));
    if (ok == true) {
      await NotesDatabase.instance.delete(_note!.id!);
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? 'New Note' : 'Edit Note'), actions: [if (!_isNew) IconButton(icon: Icon(Icons.delete), onPressed: _delete)]),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(children: [TextField(controller: _titleCtrl, decoration: InputDecoration(labelText: 'Title')), SizedBox(height: 8), Expanded(child: TextField(controller: _contentCtrl, decoration: InputDecoration(labelText: 'Content'), maxLines: null, expands: true, keyboardType: TextInputType.multiline)), SizedBox(height: 8), ElevatedButton(onPressed: _save, child: Text('Save'))]),
      ),
    );
  }
}

// -------------------- File Storage Screen --------------------
class FileStorageScreen extends StatefulWidget {
  @override
  State<FileStorageScreen> createState() => _FileStorageScreenState();
}

class _FileStorageScreenState extends State<FileStorageScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _fileContent = '';

  Future<String> get _localPath async {
    final dir = await getApplicationDocumentsDirectory();
    return dir.path;
  }

  Future<File> get _localFile async {
    final path = await _localPath;
    return File(p.join(path, 'user_data.txt'));
  }

  Future<void> _write() async {
    final file = await _localFile;
    await file.writeAsString(_ctrl.text);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('File saved')));
  }

  Future<void> _read() async {
    try {
      final file = await _localFile;
      final s = await file.readAsString();
      setState(() => _fileContent = s);
    } catch (e) {
      setState(() => _fileContent = 'No file found');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(children: [TextField(controller: _ctrl, decoration: InputDecoration(labelText: 'Text to save to user_data.txt')), SizedBox(height: 8), Row(children: [ElevatedButton(onPressed: _write, child: Text('Write')), SizedBox(width: 8), ElevatedButton(onPressed: _read, child: Text('Read'))]), SizedBox(height: 12), Text('File content:'), SizedBox(height: 8), Expanded(child: SingleChildScrollView(child: Text(_fileContent)))],
      ),
    );
  }
}

// -------------------- Settings Screen --------------------
class SettingsScreen extends StatefulWidget {
  final void Function(bool) onToggleDark;
  final bool dark;
  final double fontSize;
  final void Function(double) onFontSizeChanged;

  const SettingsScreen({Key? key, required this.onToggleDark, required this.dark, required this.fontSize, required this.onFontSizeChanged}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _dark;
  late double _fontSize;

  @override
  void initState() {
    super.initState();
    _dark = widget.dark;
    _fontSize = widget.fontSize;
  }

  void _onDarkChanged(bool v) {
    widget.onToggleDark(v);
    setState(() => _dark = v);
  }

  void _onFontSizeChanged(double v) {
    widget.onFontSizeChanged(v);
    setState(() => _fontSize = v);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Text('Dark Mode:'), Switch(value: _dark, onChanged: _onDarkChanged)]), SizedBox(height: 12), Text('Font size: ${_fontSize.toStringAsFixed(1)}'), Slider(value: _fontSize, min: 10, max: 24, divisions: 14, onChanged: _onFontSizeChanged), SizedBox(height: 12), ElevatedButton(onPressed: () async {
        // demonstrate reading username
        final p = await SharedPreferences.getInstance();
        final username = p.getString('username') ?? '(not set)';
        final counter = p.getInt('counter') ?? 0;
        showDialog(context: context, builder: (c) => AlertDialog(title: Text('Preview'), content: Text('username: $username\ncounter: $counter'), actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text('OK'))]));
      }, child: Text('Show saved prefs'))]),
    );
  }
}

