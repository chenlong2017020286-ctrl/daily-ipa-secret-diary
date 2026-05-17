import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SecretDiaryApp());
}

class SecretDiaryApp extends StatelessWidget {
  const SecretDiaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '私密日记',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE91E63),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        cardTheme: const CardThemeData(elevation: 1),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE91E63),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        cardTheme: const CardThemeData(elevation: 1),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: PinManager.getPin(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('加载失败',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => setState(() {}),
                    child: const Text('重试'),
                  ),
                ],
              ),
            ),
          );
        }
        final pin = snapshot.data;
        if (pin == null || pin.isEmpty) {
          return const SetupPinScreen();
        }
        return LockScreen(correctPin: pin);
      },
    );
  }
}

enum Mood {
  happy('开心', Colors.amber, Icons.sentiment_very_satisfied),
  sad('难过', Colors.blue, Icons.sentiment_dissatisfied),
  calm('平静', Colors.teal, Icons.self_improvement),
  excited('兴奋', Colors.orange, Icons.celebration),
  anxious('焦虑', Colors.red, Icons.sentiment_neutral);

  const Mood(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;
}

class DiaryEntry {
  final String id;
  String title;
  String content;
  DateTime date;
  Mood mood;
  String? photoBase64;

  DiaryEntry({
    required this.id,
    required this.title,
    required this.content,
    required this.date,
    required this.mood,
    this.photoBase64,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'date': date.toIso8601String(),
        'mood': mood.index,
        'photoBase64': photoBase64,
      };

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'] as String,
        title: json['title'] as String,
        content: json['content'] as String,
        date: DateTime.parse(json['date'] as String),
        mood: Mood.values[json['mood'] as int],
        photoBase64: json['photoBase64'] as String?,
      );
}

class DiaryStorage {
  static const _entriesKey = 'diary_entries_b64';

  static Future<List<DiaryEntry>> loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getString(_entriesKey);
    if (encoded == null || encoded.isEmpty) return [];
    final jsonStr = utf8.decode(base64.decode(encoded));
    final List<dynamic> jsonList = jsonDecode(jsonStr);
    return jsonList
        .map((e) => DiaryEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveEntries(List<DiaryEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = entries.map((e) => e.toJson()).toList();
    final jsonStr = jsonEncode(jsonList);
    final encoded = base64.encode(utf8.encode(jsonStr));
    await prefs.setString(_entriesKey, encoded);
  }
}

class PinManager {
  static const _pinKey = 'diary_pin';

  static Future<String?> getPin() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pinKey);
  }

  static Future<void> setPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, pin);
  }
}

class SetupPinScreen extends StatefulWidget {
  const SetupPinScreen({super.key});

  @override
  State<SetupPinScreen> createState() => _SetupPinScreenState();
}

class _SetupPinScreenState extends State<SetupPinScreen> {
  String _firstPin = '';
  String _secondPin = '';
  bool _isConfirming = false;
  bool _hasError = false;

  void _onDigit(String digit) {
    setState(() {
      _hasError = false;
      if (_isConfirming) {
        if (_secondPin.length < 4) {
          _secondPin += digit;
          if (_secondPin.length == 4) {
            _verifyPin();
          }
        }
      } else {
        if (_firstPin.length < 4) {
          _firstPin += digit;
          if (_firstPin.length == 4) {
            setState(() => _isConfirming = true);
          }
        }
      }
    });
  }

  void _onDelete() {
    setState(() {
      _hasError = false;
      if (_isConfirming) {
        if (_secondPin.isNotEmpty) {
          _secondPin = _secondPin.substring(0, _secondPin.length - 1);
        }
      } else {
        if (_firstPin.isNotEmpty) {
          _firstPin = _firstPin.substring(0, _firstPin.length - 1);
        }
      }
    });
  }

  void _verifyPin() {
    if (_firstPin == _secondPin) {
      PinManager.setPin(_firstPin).then((_) {
        if (mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const DiaryListScreen()),
          );
        }
      });
    } else {
      setState(() {
        _hasError = true;
        _secondPin = '';
        _firstPin = '';
        _isConfirming = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pin = _isConfirming ? _secondPin : _firstPin;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline, size: 64, color: scheme.primary),
              const SizedBox(height: 24),
              Text(
                '私密日记',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 16),
              Text(
                _isConfirming ? '请再次输入密码确认' : '设置4位数字密码',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              if (_hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '两次密码不一致，请重新设置',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (i) {
                  final filled = i < pin.length;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: filled
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      border: Border.all(
                        color: filled ? scheme.primary : scheme.outline,
                        width: 2,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 40),
              PinPad(onDigit: _onDigit, onDelete: _onDelete),
            ],
          ),
        ),
      ),
    );
  }
}

class LockScreen extends StatefulWidget {
  final String correctPin;

  const LockScreen({super.key, required this.correctPin});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  String _enteredPin = '';
  bool _hasError = false;
  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onDigit(String digit) {
    if (_enteredPin.length < 4) {
      setState(() {
        _hasError = false;
        _enteredPin += digit;
        if (_enteredPin.length == 4) {
          _checkPin();
        }
      });
    }
  }

  void _onDelete() {
    setState(() {
      _hasError = false;
      if (_enteredPin.isNotEmpty) {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      }
    });
  }

  void _checkPin() {
    if (_enteredPin == widget.correctPin) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DiaryListScreen()),
      );
    } else {
      setState(() {
        _hasError = true;
        _enteredPin = '';
      });
      _shakeController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: AnimatedBuilder(
            animation: _shakeAnimation,
            builder: (context, child) {
              final offset = _hasError
                  ? sin(_shakeAnimation.value * pi * 3) * 10
                  : 0.0;
              return Transform.translate(
                offset: Offset(offset, 0),
                child: child,
              );
            },
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock, size: 64, color: scheme.primary),
                const SizedBox(height: 24),
                Text(
                  '私密日记',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 16),
                Text(
                  _hasError ? '密码错误，请重试' : '请输入密码',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: _hasError
                            ? scheme.error
                            : scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (i) {
                    final filled = i < _enteredPin.length;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled
                            ? scheme.primary
                            : scheme.surfaceContainerHighest,
                        border: Border.all(
                          color: _hasError
                              ? scheme.error
                              : filled
                                  ? scheme.primary
                                  : scheme.outline,
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 40),
                PinPad(onDigit: _onDigit, onDelete: _onDelete),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DiaryListScreen extends StatefulWidget {
  const DiaryListScreen({super.key});

  @override
  State<DiaryListScreen> createState() => _DiaryListScreenState();
}

class _DiaryListScreenState extends State<DiaryListScreen> {
  List<DiaryEntry> _entries = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    final entries = await DiaryStorage.loadEntries();
    entries.sort((a, b) => b.date.compareTo(a.date));
    setState(() {
      _entries = entries;
      _isLoading = false;
    });
  }

  Future<void> _deleteEntry(String id) async {
    setState(() => _entries.removeWhere((e) => e.id == id));
    await DiaryStorage.saveEntries(_entries);
  }

  void _navigateToEntry({DiaryEntry? entry}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiaryEntryEditScreen(existingEntry: entry),
      ),
    );
    _loadEntries();
  }

  String _formatDate(DateTime date) {
    return '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('私密日记'),
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_reset),
            tooltip: '修改密码',
            onPressed: () async {
              final navigator = Navigator.of(context);
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('diary_pin');
              if (mounted) {
                navigator.pushReplacement(
                  MaterialPageRoute(builder: (_) => const AuthGate()),
                );
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.book_outlined,
                          size: 80, color: scheme.outline),
                      const SizedBox(height: 16),
                      Text(
                        '还没有日记',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '点击下方按钮开始记录',
                        style:
                            Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: scheme.outline,
                                ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _entries.length,
                  itemBuilder: (context, index) {
                    final entry = _entries[index];
                    return Dismissible(
                      key: Key(entry.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: scheme.error,
                        child: Icon(Icons.delete, color: scheme.onError),
                      ),
                      confirmDismiss: (direction) async {
                        return await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('确认删除'),
                            content:
                                Text('确定要删除"${entry.title}"吗？'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('取消'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: Text('删除',
                                    style:
                                        TextStyle(color: scheme.error)),
                              ),
                            ],
                          ),
                        );
                      },
                      onDismissed: (_) => _deleteEntry(entry.id),
                      child: Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _navigateToEntry(entry: entry),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: entry.mood.color
                                        .withAlpha(38),
                                    borderRadius:
                                        BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    entry.mood.icon,
                                    color: entry.mood.color,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        entry.content,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: scheme
                                                  .onSurfaceVariant,
                                            ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      entry.mood.label,
                                      style: TextStyle(
                                        color: entry.mood.color,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _formatDate(entry.date),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: scheme.outline,
                                          ),
                                    ),
                                    if (entry.photoBase64 != null)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(top: 4),
                                        child: Icon(
                                          Icons.image,
                                          size: 16,
                                          color: scheme.outline,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _navigateToEntry(),
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        icon: const Icon(Icons.edit_note),
        label: const Text('写日记'),
      ),
    );
  }
}

class DiaryEntryEditScreen extends StatefulWidget {
  final DiaryEntry? existingEntry;

  const DiaryEntryEditScreen({super.key, this.existingEntry});

  @override
  State<DiaryEntryEditScreen> createState() => _DiaryEntryEditScreenState();
}

class _DiaryEntryEditScreenState extends State<DiaryEntryEditScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late DateTime _selectedDate;
  late Mood _selectedMood;
  String? _photoBase64;
  final ImagePicker _picker = ImagePicker();

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.existingEntry;
    _titleController = TextEditingController(text: entry?.title ?? '');
    _contentController = TextEditingController(text: entry?.content ?? '');
    _selectedDate = entry?.date ?? DateTime.now();
    _selectedMood = entry?.mood ?? Mood.calm;
    _photoBase64 = entry?.photoBase64;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('从相册选择'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('拍照'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    final picked = await _picker.pickImage(source: source, maxWidth: 800);
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    setState(() {
      _photoBase64 = base64Encode(bytes);
    });
  }

  void _removePhoto() {
    setState(() => _photoBase64 = null);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('zh'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请输入标题')),
      );
      return;
    }

    final entry = DiaryEntry(
      id: widget.existingEntry?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      content: _contentController.text.trim(),
      date: _selectedDate,
      mood: _selectedMood,
      photoBase64: _photoBase64,
    );

    final entries = await DiaryStorage.loadEntries();
    if (_isEditing) {
      final idx = entries.indexWhere((e) => e.id == entry.id);
      if (idx != -1) entries[idx] = entry;
    } else {
      entries.insert(0, entry);
    }
    await DiaryStorage.saveEntries(entries);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除这条日记吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              '删除',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && _isEditing) {
      final entries = await DiaryStorage.loadEntries();
      entries.removeWhere((e) => e.id == widget.existingEntry!.id);
      await DiaryStorage.saveEntries(entries);
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '编辑日记' : '写日记'),
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.delete, color: scheme.error),
              tooltip: '删除',
              onPressed: _delete,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: '标题',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(
                labelText: '内容',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              maxLines: 5,
              textInputAction: TextInputAction.newline,
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: '日期',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(
                  '${_selectedDate.year}年${_selectedDate.month}月${_selectedDate.day}日',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('心情', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Mood.values.map((mood) {
                final selected = _selectedMood == mood;
                return ChoiceChip(
                  label: Text(mood.label),
                  selected: selected,
                  selectedColor: mood.color.withAlpha(76),
                  backgroundColor: scheme.surfaceContainerHighest,
                  labelStyle: TextStyle(
                    color: selected
                        ? mood.color
                        : scheme.onSurfaceVariant,
                    fontWeight:
                        selected ? FontWeight.w600 : FontWeight.normal,
                  ),
                  side: BorderSide(
                    color: selected ? mood.color : Colors.transparent,
                  ),
                  onSelected: (val) {
                    if (val) setState(() => _selectedMood = mood);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text('照片', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (_photoBase64 != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  base64Decode(_photoBase64!),
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _removePhoto,
                icon: const Icon(Icons.delete, size: 18),
                label: const Text('移除照片'),
                style:
                    TextButton.styleFrom(foregroundColor: scheme.error),
              ),
            ] else
              OutlinedButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('添加照片'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: Text(_isEditing ? '保存修改' : '保存日记'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PinPad extends StatelessWidget {
  final void Function(String digit) onDigit;
  final VoidCallback onDelete;

  const PinPad({super.key, required this.onDigit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (col) {
                final digit = (row * 3 + col + 1).toString();
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: _PinButton(
                    label: digit,
                    onTap: () => onDigit(digit),
                  ),
                );
              }),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 68 + 24),
              _PinButton(
                label: '0',
                onTap: () => onDigit('0'),
              ),
              const SizedBox(width: 24),
              _PinButton(
                label: '⌫',
                onTap: onDelete,
                isAction: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PinButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isAction;

  const _PinButton({
    required this.label,
    required this.onTap,
    this.isAction = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDigit = label.length == 1 && int.tryParse(label) != null;

    return Material(
      color: isDigit ? scheme.surfaceContainerHighest : Colors.transparent,
      borderRadius: BorderRadius.circular(34),
      child: InkWell(
        borderRadius: BorderRadius.circular(34),
        onTap: onTap,
        child: Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 28,
              fontWeight: isDigit ? FontWeight.w500 : FontWeight.w400,
              color: isDigit ? scheme.onSurface : scheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}
