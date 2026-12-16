import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../utils/doc_row.dart';
import '../utils/error_text.dart';
import '../utils/format.dart';
import '../utils/validators.dart';
import 'dialogs.dart';
import 'empty_state.dart';

enum FieldType { text, multiline, number, phone, email, date, dropdown, toggle, multiSelect }

class FieldDef {
  const FieldDef(this.key, this.label, this.type,
      {this.required = false, this.options = const [], this.initial});
  final String key;
  final String label;
  final FieldType type;
  final bool required;
  final List<String> options;
  final Object? initial;
}

typedef CrudHandler = Future<void> Function(BuildContext context, String id, DocRow data);

class CrudAction {
  const CrudAction(this.label, this.handler);
  final String label;
  final CrudHandler handler;
}

class CrudConfig {
  const CrudConfig({
    required this.title,
    required this.collection,
    required this.fields,
    required this.titleOf,
    required this.subtitleOf,
    this.query,
    this.sortKey = 'name',
    this.sortDesc = false,
    this.searchKeys = const ['name'],
    this.icon = Icons.label_outline,
    this.canAdd = true,
    this.canEdit = true,
    this.canDelete = true,
    this.onTap,
    this.badgeOf,
    this.actions = const [],
    this.createExtras = const {},
    this.itemName = 'item',
    this.emptyText,
  });

  final String title;
  final CollectionReference<DocRow> collection;
  final Query<DocRow>? query;
  final List<FieldDef> fields;
  final String Function(DocRow) titleOf;
  final String Function(DocRow) subtitleOf;
  final String sortKey;
  final bool sortDesc;
  final List<String> searchKeys;
  final IconData icon;
  final bool canAdd;
  final bool canEdit;
  final bool canDelete;
  final void Function(BuildContext, String, DocRow)? onTap;
  final Widget? Function(DocRow)? badgeOf;
  final List<CrudAction> actions;
  final Map<String, dynamic> createExtras;
  final String itemName;
  final String? emptyText;
}

class CrudScreen extends StatefulWidget {
  const CrudScreen({super.key, required this.config, this.embedded = false});
  final CrudConfig config;

  /// When true, no Scaffold/AppBar is drawn (used inside tabs).
  final bool embedded;

  @override
  State<CrudScreen> createState() => _CrudScreenState();
}

class _CrudScreenState extends State<CrudScreen> {
  final _search = TextEditingController();
  String _q = '';
  late final Stream<QuerySnapshot<DocRow>> _stream;

  @override
  void initState() {
    super.initState();
    final c = widget.config;
    _stream = (c.query ?? c.collection).snapshots();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  int _cmp(DocRow a, DocRow b) {
    final k = widget.config.sortKey;
    final x = a[k];
    final y = b[k];
    int r;
    if (x is Timestamp && y is Timestamp) {
      r = x.compareTo(y);
    } else if (x is num && y is num) {
      r = x.compareTo(y);
    } else {
      r = (x?.toString() ?? '').toLowerCase().compareTo((y?.toString() ?? '').toLowerCase());
    }
    return widget.config.sortDesc ? -r : r;
  }

  Future<void> _openForm({String? id, DocRow? data}) async {
    final c = widget.config;
    final result = await showModalBottomSheet<DocRow>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FormSheet(
        title: id == null ? 'Add ${c.itemName}' : 'Edit ${c.itemName}',
        fields: c.fields,
        data: data,
      ),
    );
    if (result == null) return;
    try {
      if (id == null) {
        await c.collection.add(<String, dynamic>{
          ...result,
          ...c.createExtras,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await c.collection.doc(id).update(<String, dynamic>{
          ...result,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      if (mounted) toast(context, 'Saved');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Future<void> _delete(String id) async {
    final ok = await confirmDialog(
        context, 'Delete ${widget.config.itemName}?', 'This cannot be undone.',
        yes: 'Delete');
    if (!ok) return;
    try {
      await widget.config.collection.doc(id).delete();
      if (mounted) toast(context, 'Deleted');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e));
    }
  }

  Widget _list() {
    final c = widget.config;
    return Column(
      children: [
        if (c.searchKeys.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                  hintText: 'Search', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
            ),
          ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<DocRow>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(friendlyError(snap.error!)),
                  ),
                );
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              var rows = rowsOf(snap.data!);
              if (_q.isNotEmpty) {
                rows = rows
                    .where((r) => c.searchKeys
                        .any((k) => (r[k]?.toString() ?? '').toLowerCase().contains(_q)))
                    .toList();
              }
              rows.sort(_cmp);
              if (rows.isEmpty) {
                return EmptyState(
                    icon: c.icon, text: c.emptyText ?? 'No ${c.itemName}s yet.');
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                itemCount: rows.length,
                itemBuilder: (ctx, i) {
                  final r = rows[i];
                  final id = r['id'] as String;
                  final badge = c.badgeOf?.call(r);
                  return Card(
                    child: ListTile(
                      leading: Icon(c.icon, color: AppColors.gold),
                      title: Text(c.titleOf(r)),
                      subtitle: Text(c.subtitleOf(r)),
                      isThreeLine: c.subtitleOf(r).length > 40,
                      onTap: () {
                        if (c.onTap != null) {
                          c.onTap!(ctx, id, r);
                        } else if (c.canEdit) {
                          _openForm(id: id, data: r);
                        }
                      },
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (badge != null) badge,
                          if (c.canEdit || c.canDelete || c.actions.isNotEmpty)
                            PopupMenuButton<String>(
                              onSelected: (v) async {
                                if (v == 'edit') {
                                  _openForm(id: id, data: r);
                                } else if (v == 'delete') {
                                  _delete(id);
                                } else if (v.startsWith('a')) {
                                  final idx = int.parse(v.substring(1));
                                  try {
                                    await c.actions[idx].handler(context, id, r);
                                  } catch (e) {
                                    if (mounted) toast(context, friendlyError(e));
                                  }
                                }
                              },
                              itemBuilder: (_) => [
                                if (c.canEdit)
                                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                for (var k = 0; k < c.actions.length; k++)
                                  PopupMenuItem(value: 'a$k', child: Text(c.actions[k].label)),
                                if (c.canDelete)
                                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    if (widget.embedded) return _list();
    return Scaffold(
      appBar: AppBar(title: Text(c.title)),
      floatingActionButton: c.canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add),
              label: Text('Add ${c.itemName}'),
            )
          : null,
      body: _list(),
    );
  }
}

class _FormSheet extends StatefulWidget {
  const _FormSheet({required this.title, required this.fields, this.data});
  final String title;
  final List<FieldDef> fields;
  final DocRow? data;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _key = GlobalKey<FormState>();
  final Map<String, TextEditingController> _ctl = {};
  final Map<String, Object?> _vals = {};

  static String _text(Object? v) {
    if (v == null) return '';
    if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
    return v.toString();
  }

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final existing = widget.data?[f.key];
      switch (f.type) {
        case FieldType.date:
          _vals[f.key] = asDate(existing ?? f.initial);
          break;
        case FieldType.dropdown:
          final v = (existing ?? f.initial)?.toString();
          _vals[f.key] = f.options.contains(v)
              ? v
              : (f.options.isNotEmpty ? f.options.first : null);
          break;
        case FieldType.toggle:
          _vals[f.key] = existing is bool ? existing : (f.initial is bool ? f.initial : true);
          break;
        case FieldType.multiSelect:
          _vals[f.key] = asStrings(existing);
          break;
        default:
          _ctl[f.key] = TextEditingController(text: _text(existing ?? f.initial));
      }
    }
  }

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate(FieldDef f, String? v) {
    final t = (v ?? '').trim();
    if (f.required && t.isEmpty) return '${f.label} is required';
    if (t.isEmpty) return null;
    switch (f.type) {
      case FieldType.number:
        return Validators.amount(t, f.label);
      case FieldType.phone:
        return Validators.phone(t);
      case FieldType.email:
        return Validators.email(t);
      default:
        return null;
    }
  }

  void _save() {
    if (!_key.currentState!.validate()) return;
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      switch (f.type) {
        case FieldType.number:
          final t = _ctl[f.key]!.text.trim();
          out[f.key] = t.isEmpty ? 0.0 : double.parse(t);
          break;
        case FieldType.date:
          final d = _vals[f.key] as DateTime?;
          out[f.key] = d == null ? null : Timestamp.fromDate(d);
          break;
        case FieldType.dropdown:
        case FieldType.toggle:
        case FieldType.multiSelect:
          out[f.key] = _vals[f.key];
          break;
        default:
          out[f.key] = _ctl[f.key]!.text.trim();
      }
    }
    Navigator.pop(context, out);
  }

  Widget _field(FieldDef f) {
    final label = f.required ? '${f.label} *' : f.label;
    switch (f.type) {
      case FieldType.date:
        final cur = _vals[f.key] as DateTime?;
        return InkWell(
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: cur ?? DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime(2100),
            );
            if (d != null) setState(() => _vals[f.key] = d);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: f.label,
              suffixIcon: cur != null && !f.required
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _vals[f.key] = null))
                  : const Icon(Icons.calendar_today),
            ),
            child: Text(cur == null ? 'Not set' : dateFmt.format(cur)),
          ),
        );
      case FieldType.dropdown:
        return InputDecorator(
          decoration: InputDecoration(labelText: f.label),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _vals[f.key] as String?,
              isExpanded: true,
              items: [
                for (final o in f.options) DropdownMenuItem(value: o, child: Text(o)),
              ],
              onChanged: (v) => setState(() => _vals[f.key] = v),
            ),
          ),
        );
      case FieldType.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          value: _vals[f.key] == true,
          onChanged: (v) => setState(() => _vals[f.key] = v),
        );
      case FieldType.multiSelect:
        final sel = (_vals[f.key] as List<String>);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.label, style: const TextStyle(color: AppColors.grey)),
            const SizedBox(height: 6),
            if (f.options.isEmpty)
              const Text('Nothing to choose yet.', style: TextStyle(color: AppColors.grey)),
            Wrap(
              spacing: 8,
              children: [
                for (final o in f.options)
                  FilterChip(
                    label: Text(o),
                    selected: sel.contains(o),
                    onSelected: (on) => setState(() {
                      if (on) {
                        sel.add(o);
                      } else {
                        sel.remove(o);
                      }
                    }),
                  ),
              ],
            ),
          ],
        );
      default:
        TextInputType? kt;
        if (f.type == FieldType.number) kt = const TextInputType.numberWithOptions(decimal: true);
        if (f.type == FieldType.phone) kt = TextInputType.phone;
        if (f.type == FieldType.email) kt = TextInputType.emailAddress;
        return TextFormField(
          controller: _ctl[f.key],
          keyboardType: kt,
          maxLines: f.type == FieldType.multiline ? 3 : 1,
          decoration: InputDecoration(labelText: label),
          validator: (v) => _validate(f, v),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              for (final f in widget.fields)
                Padding(padding: const EdgeInsets.only(bottom: 14), child: _field(f)),
              ElevatedButton(onPressed: _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }
}
