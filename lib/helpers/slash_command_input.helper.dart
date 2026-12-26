// lib/helpers/slash_command_input.helper.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Coordinates selected `/command` pills with a [TextEditingController].
class SlashCommandInputHelper {
  SlashCommandInputHelper({
    required this.textController,
    required this.draft,
    required this.selectedCommands,
  });

  static const String sentinel = '\u200B';

  final TextEditingController textController;
  final RxString draft;
  final RxList<String> selectedCommands;

  bool _hadVisibleText = false;
  bool _syncing = false;

  String get cleanText => textController.text.replaceAll(sentinel, '');

  bool handleTextChanged(String rawValue) {
    if (_syncing) return false;
    final clean = rawValue.replaceAll(sentinel, '');
    final hasSentinel = rawValue.contains(sentinel);

    if (clean.isEmpty && selectedCommands.isNotEmpty) {
      if (_hadVisibleText) {
        _hadVisibleText = false;
        draft.value = '';
        _writeRaw(sentinel, offset: 1);
        return false;
      }
      if (!hasSentinel) {
        selectedCommands.removeLast();
        draft.value = '';
        _writeRaw(
          selectedCommands.isNotEmpty ? sentinel : '',
          offset: selectedCommands.isNotEmpty ? 1 : 0,
        );
        return true;
      }
      draft.value = '';
      return false;
    }

    _hadVisibleText = clean.isNotEmpty;
    draft.value = clean;
    if (hasSentinel) {
      _writeRaw(clean, offset: clean.length);
    }
    return false;
  }

  KeyEventResult handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        cleanText.isEmpty &&
        selectedCommands.isNotEmpty) {
      selectedCommands.removeLast();
      syncAfterPillChange();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void toggleCommand(String command, {bool stripLeadingSlashQuery = false}) {
    final cleanCmd = command.trim();
    if (cleanCmd.isEmpty) return;

    if (selectedCommands.contains(cleanCmd)) {
      selectedCommands.remove(cleanCmd);
    } else {
      selectedCommands.add(cleanCmd);
    }

    var current = cleanText;
    if (stripLeadingSlashQuery) {
      final trimmedLeft = current.trimLeft();
      if (trimmedLeft.startsWith('/') && !trimmedLeft.contains(RegExp(r'\s'))) {
        current = '';
      }
    }

    _hadVisibleText = current.isNotEmpty;
    draft.value = current;
    _writeRaw(
      current.isEmpty
          ? (selectedCommands.isNotEmpty ? sentinel : '')
          : current,
      offset: current.isEmpty
          ? (selectedCommands.isNotEmpty ? 1 : 0)
          : current.length,
    );
  }

  void removeCommand(String command) {
    if (!selectedCommands.remove(command)) return;
    syncAfterPillChange();
  }

  void syncAfterPillChange() {
    final current = cleanText;
    _hadVisibleText = current.isNotEmpty;
    draft.value = current;
    if (current.isEmpty) {
      _writeRaw(
        selectedCommands.isNotEmpty ? sentinel : '',
        offset: selectedCommands.isNotEmpty ? 1 : 0,
      );
    }
  }

  String buildOutgoingPrompt() {
    final commands = selectedCommands.join(' ').trim();
    final typed = cleanText.trim();
    if (commands.isEmpty) return typed;
    if (typed.isEmpty) return commands;
    return '$commands $typed';
  }

  void clearAll() {
    selectedCommands.clear();
    _hadVisibleText = false;
    draft.value = '';
    _writeRaw('', offset: 0);
  }

  void setText(String text) {
    final clean = text.replaceAll(sentinel, '');
    _hadVisibleText = clean.isNotEmpty;
    draft.value = clean;
    if (clean.isEmpty && selectedCommands.isNotEmpty) {
      _writeRaw(sentinel, offset: 1);
    } else {
      _writeRaw(clean, offset: clean.length);
    }
  }

  void _writeRaw(String text, {required int offset}) {
    _syncing = true;
    try {
      textController.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: offset),
      );
    } finally {
      _syncing = false;
    }
  }

  static bool shouldShowPalette(String draftText) {
    final trimmedLeft = draftText.trimLeft();
    return trimmedLeft.startsWith('/') && !trimmedLeft.contains(RegExp(r'\s'));
  }

  static List<T> filterByDraft<T>({
    required String draftText,
    required List<T> presets,
    required String Function(T) commandOf,
    required String Function(T) nameOf,
    required String Function(T) descriptionOf,
  }) {
    final trimmedLeft = draftText.trimLeft();
    if (!trimmedLeft.startsWith('/') || trimmedLeft.contains(RegExp(r'\s'))) {
      return presets;
    }
    final query = trimmedLeft.substring(1).toLowerCase();
    if (query.isEmpty) return presets;
    return presets
        .where(
          (item) =>
              commandOf(item).toLowerCase().contains(query) ||
              nameOf(item).toLowerCase().contains(query) ||
              descriptionOf(item).toLowerCase().contains(query),
        )
        .toList(growable: false);
  }
}
