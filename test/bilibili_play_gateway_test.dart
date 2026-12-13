import 'package:flutter_test/flutter_test.dart';
import 'package:pure_live/core/site/bilibili_site.dart';

void main() {
  group('Bilibili play-gateway', () {
    test('parses variants with BILI-QN and keeps pathway order', () {
      const master = '''
#EXTM3U
#EXT-X-CONTENT-STEERING:SERVER-URI="reserved",PATHWAY-ID="https://cn-cq-ct-01-64.bilivideo.com"
#EXT-X-STREAM-INF:BANDWIDTH=6206306,RESOLUTION=1920x1080,CODECS="avc1.640028",BILI-QN=10000,PATHWAY-ID="https://a.bilivideo.com"
https://a.bilivideo.com/live-bvc/1/live_5hvsq_S9LHuF2_zigx/index.m3u8?qn=10000
#EXT-X-STREAM-INF:BANDWIDTH=6206306,RESOLUTION=1920x1080,CODECS="avc1.640028",BILI-QN=10000,PATHWAY-ID="https://b.bilivideo.com"
https://b.bilivideo.com/live-bvc/1/live_5hvsq_S9LHuF2_zigx/index.m3u8?qn=10000
#EXT-X-STREAM-INF:BANDWIDTH=2012463,RESOLUTION=1280x720,CODECS="avc1.4d401f",BILI-QN=250,PATHWAY-ID="https://c.bilivideo.com"
https://c.bilivideo.com/live-bvc/1/live_5hvsq_S9LHuF2_zigx/index.m3u8?qn=250
''';

      final variants = BiliBiliSite.parseGatewayVariants(master);

      expect(variants, hasLength(3));
      expect(variants.map((e) => e.qn), [10000, 10000, 250]);
      expect(variants.first.url, contains('a.bilivideo.com'));
      expect(variants.every((e) => e.url.startsWith('https://')), isTrue);
    });

    test('strips container extension and takes the directory for fmp4', () {
      final names = BiliBiliSite.gatewayStreamNames({
        'stream': [
          {
            'format': [
              {
                'codec': [
                  {'base_url': '/live-bvc/120859/live_wc5xm8_SlzbP2z_1331.flv'},
                  {'base_url': '/live-bvc/866148/live_wc5xm8_SlzbP2z_1331.m3u8'},
                  {'base_url': '/live-bvc/756707/live_wc5xm8_SlzbP2z_1331/index.m3u8'},
                ],
              },
            ],
          },
        ],
      });

      // 同一编码的 flv/hls/fmp4 推出同一个名字，去重后只剩一条
      expect(names, ['live_wc5xm8_SlzbP2z_1331']);
    });

    test('keeps distinct stream names up to the limit', () {
      final names = BiliBiliSite.gatewayStreamNames({
        'stream': [
          {
            'format': [
              {
                'codec': [
                  {'base_url': '/live-bvc/1/live_a_1_2.flv'},
                  {'base_url': '/live-bvc/2/live_b_3_4.flv'},
                  {'base_url': '/live-bvc/3/live_c_5_6.flv'},
                  {'base_url': '/live-bvc/4/live_d_7_8.flv'},
                ],
              },
            ],
          },
        ],
      }, limit: 2);

      expect(names, ['live_a_1_2', 'live_b_3_4']);
    });

    test('returns empty when master has no stream-inf lines', () {
      expect(BiliBiliSite.parseGatewayVariants('#EXTM3U\n#EXT-X-ENDLIST\n'), isEmpty);
      expect(BiliBiliSite.gatewayStreamNames({'stream': []}), isEmpty);
    });
  });
}
