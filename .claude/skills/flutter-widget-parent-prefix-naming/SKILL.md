---
name: flutter-widget-parent-prefix-naming
description: Enforces the Flutter widget naming convention in the Coin Log app that a sub-widget's class name starts with the full name of the widget that uses it (RecordDetails -> _RecordDetailsKeyboard -> _RecordDetailsKeyboardButton). Use when creating, extracting, splitting, renaming, reviewing or refactoring Flutter widget classes in app/lib, including turning a _buildXxx() method into a widget.
---

# Flutter Widget Parent-Prefix Naming Convention

## Objective

A widget that exists to be part of another widget MUST be named with the full name of that parent widget as a prefix.

A reader should know, from the class name alone, which screen or widget a sub-widget belongs to and where it sits in the tree.

**Primary principle:**

```text
[ParentWidgetName][Part]
```

`ParentWidgetName` is the complete name of the widget that builds it, without the leading `_`. `Part` is what the sub-widget is, in PascalCase.

The prefix is the parent's whole name, which already includes the grandparent's name, so the class name spells out the entire path from the top widget:

```text
RecordDetails
  -> _RecordDetailsKeyboard
       -> _RecordDetailsKeyboardButton
```

## 1. Standard Naming Rules

**Preferred:**

```dart
class RecordImageImport extends StatefulWidget { ... }

class _RecordImageImportPickingStage extends StatelessWidget { ... }
class _RecordImageImportPickingStageImageThumbnail extends StatelessWidget { ... }
class _RecordImageImportPickingStageAddImageTile extends StatelessWidget { ... }

class _RecordImageImportProcessingStage extends StatelessWidget { ... }

class _RecordImageImportReviewStage extends StatelessWidget { ... }
class _RecordImageImportReviewStageScannedRecordDay extends StatelessWidget { ... }
class _RecordImageImportReviewStageScannedRecordDayBodyItem extends StatelessWidget { ... }
```

**Avoid:**

```dart
class _PickingStage extends StatelessWidget { ... }      // which screen?
class _ImageThumbnail extends StatelessWidget { ... }    // used by which widget?
class _TypeChip extends StatelessWidget { ... }          // parent name skipped
class _ImportReviewStage extends StatelessWidget { ... } // parent name shortened
```

Rules:
- Use the parent's **full** name. Do not shorten `RecordImageImport` to `Import` or `RII`.
- Do not skip a level. A widget built by `_RecordImageImportReviewStageScannedRecordDay` is `_RecordImageImportReviewStageScannedRecordDay[Part]`, not `_RecordImageImportReviewStage[Part]` or `_RecordImageImport[Part]`.
- Long names are expected and accepted. Do not cut the chain to make a name shorter.

## 2. Which Widget Is the Parent

The parent is the widget whose `build` method creates the sub-widget, not the `State` class.

- A sub-widget built inside `_RecordImageImportState.build` has the parent `RecordImageImport`, so it is named `_RecordImageImport[Part]`, never `_RecordImageImportState[Part]`.
- A sub-widget used by more than one widget takes the name of the **closest widget that uses all of them**. For example, an image tile used by both the picking stage and the review stage of `RecordImageImport` is `_RecordImageImport[Part]`.

## 3. Private or Public

The prefix rule is separate from Dart privacy. Choose the leading `_` the usual way:

- Use `_` when the widget is only used in its own file (the normal case for sub-widgets).
- Leave it off when another file uses it. It still keeps the parent prefix (`RecordDetailsKeyboard`).
- Never put a `_` in the middle of a name: `_RecordDetails_Keyboard` is wrong.

`State` classes keep Flutter's own pattern: `_[WidgetName]State`, for example `_RecordDetailsKeyboardButtonState`.

## 4. Extracting `_buildXxx()` Methods

When a `_buildXxx(context)` method is turned into its own widget class, name the class after the widget that called the method plus what the method built:

| Method in `_RecordImageImportState` | Widget class |
|---|---|
| `_buildPickingStage(context)` | `_RecordImageImportPickingStage` |
| `_buildProcessingStage(context)` | `_RecordImageImportProcessingStage` |
| `_buildReviewStage(context)` | `_RecordImageImportReviewStage` |

Then rename the sub-widgets the extracted widget builds so they carry the new, longer prefix.

## 5. Renaming Existing Widgets

- When you add or extract a widget in a file, rename that file's sub-widgets so they follow this pattern too, to keep each file consistent.
- When a widget is moved under a different parent, rename it and every widget below it.
- Rename whole words only. Replace the longest names first, so a short name is not replaced inside a longer one (`_ScannedRecordDayBodyItem` before `_ScannedRecordDay`).
- Update every use of the old name: constructors, type annotations and `[ClassName]` references in doc comments.
- For a public widget, also update every file that imports it.

## 6. Scope

This convention covers **widget classes** (`StatelessWidget`, `StatefulWidget`) and their `State` classes.

It does not cover:
- Top-level screens and shared widgets, which are not part of another widget: `RecordDetails`, `RecordImageImport`, and widgets in `shared_widgets/` such as `SwitchButton` keep their own names.
- Models, DTOs, services, enums and helper functions.
- Widgets from Flutter or packages.

## 7. Important Restrictions

- Do not shorten or abbreviate the parent name.
- Do not skip levels in the chain.
- Do not use the `State` class name as the prefix.
- Do not add a prefix to top-level screens or shared widgets.
- Do not rename widgets in other files while doing something else. Section 5 only covers the file you are working in.

## 8. Final Expected Behavior

Whenever Claude Code creates, extracts or renames a widget that is part of another widget, it MUST name it with the full name of its parent widget as a prefix.

```dart
class RecordDetails extends StatefulWidget { ... }
class _RecordDetailsState extends State<RecordDetails> { ... }

class _RecordDetailsKeyboard extends StatefulWidget { ... }
class _RecordDetailsKeyboardState extends State<_RecordDetailsKeyboard> { ... }

class _RecordDetailsKeyboardButton extends StatefulWidget { ... }
```

**Final rule:**

A sub-widget's name is its parent widget's full name followed by what the sub-widget is, so the name reads as its path in the widget tree: "the button of the keyboard of RecordDetails" -> `_RecordDetailsKeyboardButton`.
