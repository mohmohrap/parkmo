import 'package:material_ui/material_ui.dart';
import 'models.dart';
import 'storage.dart';

void main() => runApp(const ParkMo());

class ParkMo extends StatelessWidget {
  const ParkMo({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Parking Manager',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1E5A72),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [TodayScreen(), AddScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'Parked today'),
          NavigationDestination(icon: Icon(Icons.add_circle_outline), label: 'Add vehicle'),
        ],
      ),
    );
  }
}

// =====================================================================
// TODAY SCREEN — search by name or plate
// =====================================================================
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  final Storage _storage = Storage();
  String _query = '';
  List<ParkedEntry> _today = [];
  Map<String, Person> _people = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final parked = await _storage.getParked();
    final peopleList = await _storage.getPeople();
    final peopleMap = {for (final p in peopleList) p.id: p};
    final today = todayString();
    setState(() {
      _today = parked.where((e) => e.date == today).toList();
      _people = peopleMap;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? _today
        : _today.where((e) {
            final person = _people[e.personId];
            final name = person?.name.toLowerCase() ?? '';
            final plate = e.plate.toLowerCase();
            final q = _query.toLowerCase();
            return name.contains(q) || plate.contains(q);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Parked today')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Search by name or plate number',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () => setState(() => _query = ''),
                            )
                          : null,
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${filtered.length} of ${_today.length} parked today',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(child: Text('No vehicles match.'))
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(),
                          itemBuilder: (_, i) {
                            final e = filtered[i];
                            final person = _people[e.personId];
                            return ListTile(
                              leading: const CircleAvatar(child: Icon(Icons.directions_car)),
                              title: Text(
                                e.plate,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${person?.name ?? "Unknown"} · ${person?.phone ?? "—"}',
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

// =====================================================================
// ADD SCREEN — 3 searchable slots with auto-fill + colour-gated button
// =====================================================================
class AddScreen extends StatefulWidget {
  const AddScreen({super.key});
  @override
  State<AddScreen> createState() => _AddScreenState();
}

class _AddScreenState extends State<AddScreen> {
  final Storage _storage = Storage();

  // Text controllers for the 3 slots
  final _plateCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  List<Vehicle> _vehicles = [];
  List<Person> _people = [];

  // Selected person/vehicle from dropdown auto-complete
  String? _selectedPersonId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
    // re-evaluate button enable state whenever text changes
    _plateCtrl.addListener(_onFieldChanged);
    _nameCtrl.addListener(_onFieldChanged);
    _phoneCtrl.addListener(_onFieldChanged);
  }

  Future<void> _load() async {
    final v = await _storage.getVehicles();
    final p = await _storage.getPeople();
    setState(() {
      _vehicles = v;
      _people = p;
    });
  }

  void _onFieldChanged() => setState(() {});

  // All 3 fields must be non-empty (plus a person must be resolvable)
  bool get _canSave {
    return _plateCtrl.text.trim().isNotEmpty &&
        _nameCtrl.text.trim().isNotEmpty &&
        _phoneCtrl.text.trim().isNotEmpty;
  }

  Person? get _personById =>
      _people.where((p) => p.id == _selectedPersonId).cast<Person?>().firstOrNull;

  // Plate suggestions filtered as you type
  List<Vehicle> get _plateSuggestions {
    final q = _plateCtrl.text.trim().toUpperCase();
    if (q.isEmpty) return [];
    return _vehicles.where((v) => v.plate.toUpperCase().contains(q)).toList();
  }

  // Name suggestions (when typing a name, show people that match)
  List<Person> get _nameSuggestions {
    final q = _nameCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return [];
    return _people.where((p) => p.name.toLowerCase().contains(q)).toList();
  }

  // When a plate is chosen -> autofill name+phone from linked person
  void _selectPlate(String plate) {
    final v = _vehicles.firstWhere(
      (v) => v.plate.toUpperCase() == plate.toUpperCase(),
      orElse: () => throw StateError('no vehicle'),
    );
    final person = _people.firstWhere(
      (p) => p.id == v.personId,
      orElse: () => Person(id: '', name: 'Unknown', phone: ''),
    );
    setState(() {
      _plateCtrl.text = v.plate;
      _selectedPersonId = person.id;
      if (person.id.isNotEmpty) {
        _nameCtrl.text = person.name;
        _phoneCtrl.text = person.phone;
      }
      // close keyboard / dropdown
      FocusScope.of(context).unfocus();
    });
  }

  // When a name is chosen -> autofill plate (if a vehicle exists for them)
  void _selectPerson(Person person) {
    setState(() {
      _selectedPersonId = person.id;
      _nameCtrl.text = person.name;
      _phoneCtrl.text = person.phone;
      final v = _vehicles.where((v) => v.personId == person.id).toList();
      if (v.isNotEmpty) {
        _plateCtrl.text = v.first.plate;
      }
      FocusScope.of(context).unfocus();
    });
  }

  Future<void> _addVehicle() async {
    if (!_canSave || _saving) return;
    setState(() => _saving = true);

    final plate = _plateCtrl.text.trim().toUpperCase();
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    // 1) resolve/create person
    Person? person;
    if (_selectedPersonId != null) {
      person = _personById;
    }
    if (person == null) {
      // create a new person
      person = Person(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        name: name,
        phone: phone,
      );
      _people.add(person);
    } else {
      // update name/phone if user edited
      person.name = name;
      person.phone = phone;
    }

    // 2) create/update vehicle
    final existingVeh = _vehicles.where(
      (v) => v.plate.toUpperCase() == plate,
    ).toList();
    if (existingVeh.isEmpty) {
      _vehicles.add(Vehicle(plate: plate, personId: person.id));
    } else {
      // relink to current person
      final idx = _vehicles.indexOf(existingVeh.first);
      _vehicles[idx] = Vehicle(plate: plate, personId: person.id);
    }

    // 3) create parked entry for today (if not already there)
    final parked = await _storage.getParked();
    final today = todayString();
    final already = parked.any(
      (e) => e.plate.toUpperCase() == plate && e.date == today,
    );
    if (!already) {
      parked.add(ParkedEntry(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        plate: plate,
        personId: person.id,
        date: today,
      ));
    }

    // persist everything
    await _storage.savePeople(_people);
    await _storage.saveVehicles(_vehicles);
    await _storage.saveParked(parked);

    if (!mounted) return;
    setState(() {
      _saving = false;
      _selectedPersonId = person!.id;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$plate added to today\'s parking.')),
    );
  }

  @override
  void dispose() {
    _plateCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add vehicle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ---------- 1) PLATE SLOT (autocomplete) ----------
          _SlotTitle('1. Plate number', required: true),
          Autocomplete<String>(
            optionsBuilder: (TextEditingValue value) {
              if (value.text.isEmpty) return const Iterable<String>.empty();
              return _plateSuggestions.map((v) => v.plate);
            },
            onSelected: _selectPlate,
            fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
              // keep our controller in sync
              textController.text = _plateCtrl.text;
              textController.addListener(() {
                if (textController.text != _plateCtrl.text) {
                  _plateCtrl.text = textController.text;
                }
              });
              return TextField(
                controller: textController,
                focusNode: focusNode,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: 'Plate number *',
                  hintText: 'Start typing, e.g. AB123',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  suffixIcon: _plateCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _plateCtrl.clear();
                            _selectedPersonId = null;
                            _nameCtrl.clear();
                            _phoneCtrl.clear();
                          },
                        )
                      : null,
                ),
                onChanged: (v) {
                  setState(() {
                    _plateCtrl.text = v.toUpperCase();
                    _selectedPersonId = null;
                  });
                },
                onSubmitted: (_) => _tryResolveFromPlate(),
              );
            },
            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220, maxWidth: 340),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (_, i) {
                        final plate = options.elementAt(i);
                        final veh = _vehicles.firstWhere(
                          (v) => v.plate == plate,
                        );
                        final person = _people.firstWhere(
                          (p) => p.id == veh.personId,
                          orElse: () => Person(id: '', name: 'Unknown', phone: ''),
                        );
                        return ListTile(
                          dense: true,
                          title: Text(plate, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(person.name.isEmpty ? '—' : '${person.name} · ${person.phone}'),
                          onTap: () => onSelected(plate),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // ---------- 2) NAME SLOT (autocomplete) ----------
          _SlotTitle('2. Owner name', required: true),
          Autocomplete<Person>(
            optionsBuilder: (TextEditingValue value) {
              if (value.text.isEmpty) return const Iterable<Person>.empty();
              return _nameSuggestions;
            },
            displayStringForOption: (p) => p.name,
            onSelected: _selectPerson,
            fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
              textController.text = _nameCtrl.text;
              textController.addListener(() {
                if (textController.text != _nameCtrl.text) {
                  _nameCtrl.text = textController.text;
                }
              });
              return TextField(
                controller: textController,
                focusNode: focusNode,
                decoration: InputDecoration(
                  labelText: 'Name *',
                  hintText: 'Start typing a name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (v) => setState(() => _nameCtrl.text = v),
              );
            },
            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220, maxWidth: 340),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (_, i) {
                        final p = options.elementAt(i);
                        return ListTile(
                          dense: true,
                          title: Text(p.name),
                          subtitle: Text(p.phone),
                          onTap: () => onSelected(p),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // ---------- 3) PHONE SLOT (autocomplete) ----------
          _SlotTitle('3. Phone number', required: true),
          Autocomplete<String>(
            optionsBuilder: (TextEditingValue value) {
              if (value.text.isEmpty) return const Iterable<String>.empty();
              final q = value.text.toLowerCase();
              return _people
                  .where((p) => p.phone.toLowerCase().contains(q))
                  .map((p) => p.phone);
            },
            onSelected: (phone) {
              final p = _people.firstWhere((p) => p.phone == phone);
              _selectPerson(p);
            },
            fieldViewBuilder: (context, textController, focusNode, onFieldSubmitted) {
              textController.text = _phoneCtrl.text;
              textController.addListener(() {
                if (textController.text != _phoneCtrl.text) {
                  _phoneCtrl.text = textController.text;
                }
              });
              return TextField(
                controller: textController,
                focusNode: focusNode,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone number *',
                  hintText: 'Start typing a number',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onChanged: (v) => setState(() => _phoneCtrl.text = v),
              );
            },
            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220, maxWidth: 340),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (_, i) {
                        final phone = options.elementAt(i);
                        final p = _people.firstWhere((p) => p.phone == phone);
                        return ListTile(
                          dense: true,
                          title: Text(p.name),
                          subtitle: Text(p.phone),
                          onTap: () => onSelected(phone),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          // ---------- ADD BUTTON (colour gated) ----------
          FilledButton.icon(
            onPressed: _canSave && !_saving ? _addVehicle : null,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            label: const Text('Add vehicle to parking'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              disabledBackgroundColor: Colors.grey.shade300,
              disabledForegroundColor: Colors.grey.shade600,
              backgroundColor: const Color(0xFF1E5A72),
            ),
          ),
          const SizedBox(height: 8),
          if (!_canSave)
            Text(
              'Fill in all three fields to enable the button.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red.shade400),
            ),
        ],
      ),
    );
  }

  // If the user types a full plate and presses Enter, try to auto-resolve it
  void _tryResolveFromPlate() {
    final q = _plateCtrl.text.trim().toUpperCase();
    final match = _vehicles.where((v) => v.plate == q).toList();
    if (match.isNotEmpty) _selectPlate(q);
  }
}

class _SlotTitle extends StatelessWidget {
  final String text;
  final bool required;
  const _SlotTitle(this.text, {this.required = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        required ? '$text *' : text,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    );
  }
}