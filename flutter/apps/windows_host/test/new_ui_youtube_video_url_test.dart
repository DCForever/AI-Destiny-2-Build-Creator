import 'package:destiny2_windows_host/new_ui/widgets/youtube_video_url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('youtube allowlist accepts https youtube hosts only', () {
    expect(
      isAllowedYoutubeVideoUrl('https://youtube.com/watch?v=abc'),
      isTrue,
    );
    expect(
      isAllowedYoutubeVideoUrl('https://www.youtube.com/watch?v=abc'),
      isTrue,
    );
    expect(
      isAllowedYoutubeVideoUrl('https://youtu.be/abc'),
      isTrue,
    );

    // Negatives
    expect(
      isAllowedYoutubeVideoUrl('http://www.youtube.com/watch?v=abc'),
      isFalse,
    );
    expect(
      isAllowedYoutubeVideoUrl('https://example.com/watch?v=abc'),
      isFalse,
    );
    expect(
      isAllowedYoutubeVideoUrl('https://youtube.com.example.com/watch?v=abc'),
      isFalse,
    );
    expect(isAllowedYoutubeVideoUrl(''), isFalse);
    expect(isAllowedYoutubeVideoUrl(null), isFalse);
  });
}
