// lib/helpers/chat_message_stitcher.helper.dart
import 'package:rexone_mobile/models/asset.model.dart';
import 'package:rexone_mobile/modules/ai/models/ai.model.dart';

/// Merges chunked messages that share the same `split_id` and `role` into a
/// single display bubble while preserving the first message ID, full assets,
/// and the terminal chunk's status (so processing/failed/cancelled reflect the
/// whole turn).
List<AiMessageModel> stitchChunkedMessages(List<AiMessageModel> messages) {
  if (messages.length <= 1) return List<AiMessageModel>.from(messages);

  final stitched = <AiMessageModel>[];
  var index = 0;

  while (index < messages.length) {
    final current = messages[index];
    final splitId = current.metadata?.splitId;
    if (splitId == null || splitId.isEmpty) {
      stitched.add(current);
      index++;
      continue;
    }

    final group = <AiMessageModel>[current];
    var next = index + 1;
    while (next < messages.length) {
      final candidate = messages[next];
      if (candidate.metadata?.splitId == splitId &&
          candidate.role == current.role) {
        group.add(candidate);
        next++;
      } else {
        break;
      }
    }

    if (group.length == 1) {
      stitched.add(current);
      index = next;
      continue;
    }

    group.sort((a, b) {
      final idxA = a.metadata?.chunkIndex ?? 0;
      final idxB = b.metadata?.chunkIndex ?? 0;
      return idxA.compareTo(idxB);
    });

    final first = group.first;
    final last = group.last;
    final mergedAssets = <AssetModel>[];
    final seenAssetIds = <String>{};
    for (final chunk in group) {
      for (final asset in chunk.assets) {
        if (asset.id.isEmpty || seenAssetIds.add(asset.id)) {
          mergedAssets.add(asset);
        }
      }
    }

    final mergedContent = group
        .map((chunk) => chunk.content)
        .where((text) => text.isNotEmpty)
        .join('\n\n');

    stitched.add(
      first.copyWith(
        content: mergedContent,
        status: last.status ?? first.status,
        ttsStatus: last.ttsStatus ?? first.ttsStatus,
        metadata: last.metadata ?? first.metadata,
        assets: mergedAssets,
      ),
    );
    index = next;
  }

  return stitched;
}
