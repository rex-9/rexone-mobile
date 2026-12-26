import 'package:flutter_test/flutter_test.dart';
import 'package:rexone_mobile/helpers/chat_message_stitcher.helper.dart';
import 'package:rexone_mobile/modules/ai/models/ai.model.dart';

void main() {
  test('merges chunked messages sharing split_id and role in chunk_index order', () {
    final messages = [
      AiMessageModel(
        id: 'm2',
        role: 'assistant',
        content: 'Second part',
        metadata: const AiMessageMetadata(
          splitId: 's1',
          chunkIndex: 1,
          totalChunks: 2,
          status: 'completed',
        ),
        createdAt: '2026-12-26T00:00:02Z',
      ),
      AiMessageModel(
        id: 'm1',
        role: 'assistant',
        content: 'First part',
        metadata: const AiMessageMetadata(
          splitId: 's1',
          chunkIndex: 0,
          totalChunks: 2,
          status: 'processing',
        ),
        createdAt: '2026-12-26T00:00:01Z',
      ),
      AiMessageModel(
        id: 'u1',
        role: 'user',
        content: 'Follow-up',
        createdAt: '2026-12-26T00:00:03Z',
      ),
    ];

    final stitched = stitchChunkedMessages(messages);
    expect(stitched.length, 2);
    expect(stitched.first.id, 'm1');
    expect(stitched.first.content, 'First part\n\nSecond part');
    expect(stitched.last.id, 'u1');
  });

  test('keeps unrelated messages untouched', () {
    final messages = [
      AiMessageModel(
        id: 'u1',
        role: 'user',
        content: 'Hi',
        createdAt: '2026-12-26T00:00:01Z',
      ),
      AiMessageModel(
        id: 'a1',
        role: 'assistant',
        content: 'Hello',
        createdAt: '2026-12-26T00:00:02Z',
      ),
    ];

    final stitched = stitchChunkedMessages(messages);
    expect(stitched.length, 2);
    expect(stitched[0].id, 'u1');
    expect(stitched[1].id, 'a1');
  });
}
