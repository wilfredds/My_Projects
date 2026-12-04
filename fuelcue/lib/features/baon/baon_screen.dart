import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/db/database.dart';
import '../../data/repository.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/format.dart';
import '../../ui/widgets.dart';

/// The Baon library: what Filipino riders actually carry, so a cue can say
/// "half a banana" instead of "25 g of carbohydrate".
class BaonScreen extends ConsumerWidget {
  const BaonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = L10n.of(context);
    final foods = ref.watch(foodsProvider).value;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.baonTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add),
        label: Text(l10n.baonAdd),
      ),
      body: foods == null
          ? const Loading()
          : PageBody(
              children: [
                Notice(l10n.baonApproximate),
                if (foods.any((f) => !f.builtIn))
                  SectionCard(
                    title: l10n.baonMine,
                    icon: Icons.person_outline,
                    children: [
                      for (final food in foods.where((f) => !f.builtIn))
                        _FoodTile(
                          food: food,
                          onTap: () => _edit(context, food),
                        ),
                    ],
                  ),
                SectionCard(
                  title: l10n.baonBuiltIn,
                  icon: Icons.lunch_dining_outlined,
                  children: [
                    for (final food in foods.where((f) => f.builtIn))
                      _FoodTile(food: food),
                  ],
                ),
                // Room for the button, so it never covers the last food.
                const SizedBox(height: 56),
              ],
            ),
    );
  }

  void _edit(BuildContext context, FoodRow? food) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => FoodEditorScreen(food: food)));
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.food, this.onTap});

  final FoodRow food;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final fuel = FuelColors.of(context);
    final tagalog = Localizations.localeOf(context).languageCode == 'tl';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        food.isDrink ? Icons.local_drink_outlined : Icons.restaurant_outlined,
        color: food.isDrink ? fuel.drink : fuel.eat,
      ),
      title: Text(tagalog ? food.nameTl ?? food.name : food.name),
      subtitle: Text(
        l10n.baonCarbsLine(
          Fmt.number(food.carbsG),
          tagalog
              ? food.portionLabelTl ?? food.portionLabel
              : food.portionLabel,
        ),
      ),
      trailing: onTap == null ? null : const Icon(Icons.edit_outlined),
      onTap: onTap,
    );
  }
}

/// Add or change one of the rider's own foods. Built-in foods never reach
/// this screen.
class FoodEditorScreen extends ConsumerStatefulWidget {
  const FoodEditorScreen({super.key, this.food});

  final FoodRow? food;

  @override
  ConsumerState<FoodEditorScreen> createState() => _FoodEditorScreenState();
}

class _FoodEditorScreenState extends ConsumerState<FoodEditorScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.food?.name);
  late final _portion = TextEditingController(text: widget.food?.portionLabel);
  late final _carbs = TextEditingController(
    text: widget.food == null ? '' : Fmt.number(widget.food!.carbsG),
  );
  late final _sodium = TextEditingController(
    text: (widget.food?.sodiumMg ?? 0).toString(),
  );
  late final _fluid = TextEditingController(
    text: (widget.food?.fluidMl ?? 0).toString(),
  );
  late bool _isDrink = widget.food?.isDrink ?? false;

  @override
  void dispose() {
    for (final c in [_name, _portion, _carbs, _sodium, _fluid]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final navigator = Navigator.of(context);
    await ref
        .read(repositoryProvider)
        .saveFood(
          id: widget.food?.id,
          name: _name.text,
          portionLabel: _portion.text,
          carbsG: Fmt.parse(_carbs.text)!,
          sodiumMg: int.tryParse(_sodium.text) ?? 0,
          fluidMl: int.tryParse(_fluid.text) ?? 0,
          isDrink: _isDrink,
        );
    navigator.pop();
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    await ref.read(repositoryProvider).deleteFood(widget.food!.id);
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    // The server stores no '<' or '>' in a name. Saying so beats quietly
    // changing what the rider typed.
    String? required(String? text) => hasRefusedCharacters(text ?? '')
        ? l10n.fieldNoAngleBrackets
        : cleanText(text ?? '', max: Limits.foodNameMax).isEmpty
        ? l10n.fieldRequired
        : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.food == null ? l10n.baonAdd : l10n.baonEdit),
        actions: [
          if (widget.food != null)
            IconButton(
              tooltip: l10n.actionDelete,
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: PageBody(
          bottom: FilledButton(onPressed: _save, child: Text(l10n.actionSave)),
          children: [
            TextFormField(
              controller: _name,
              maxLength: Limits.foodNameMax,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              validator: required,
              decoration: InputDecoration(
                labelText: l10n.baonName,
                counterText: '',
              ),
            ),
            TextFormField(
              controller: _portion,
              maxLength: Limits.portionLabelMax,
              textInputAction: TextInputAction.next,
              validator: required,
              decoration: InputDecoration(
                labelText: l10n.baonPortion,
                counterText: '',
              ),
            ),
            NumberField(
              controller: _carbs,
              label: l10n.baonCarbs,
              min: 0,
              max: Limits.foodCarbsMax,
              decimal: true,
              decimals: Limits.carbsDecimals,
            ),
            NumberField(
              controller: _sodium,
              label: l10n.baonSodium,
              min: 0,
              max: Limits.foodSodiumMax,
              optional: true,
            ),
            NumberField(
              controller: _fluid,
              label: l10n.baonFluid,
              min: 0,
              max: Limits.foodFluidMax,
              optional: true,
              textInputAction: TextInputAction.done,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isDrink,
              onChanged: (v) => setState(() => _isDrink = v),
              title: Text(l10n.baonIsDrink),
            ),
          ],
        ),
      ),
    );
  }
}
