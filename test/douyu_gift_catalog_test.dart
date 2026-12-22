import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pure_live/core/danmaku/douyu_gift_catalog.dart';

void main() {
  group('DouyuGiftCatalog parsers', () {
    test('parseGiftList reads id, name, price and picture', () {
      final body = jsonEncode({
        'data': {
          'giftList': [
            {
              'id': 1005,
              'name': '超级火箭',
              'picUrlPrefix': 'https://gfs-op.douyucdn.cn/dygift',
              'priceInfo': {'price': 200000, 'priceType': 'YUCHI'},
              'basicInfo': {'giftPic': '/1707/a.png'},
            },
            {
              'id': 20006,
              'name': '赞',
              'picUrlPrefix': 'https://gfs-op.douyucdn.cn/dygift',
              'priceInfo': {'price': 10, 'priceType': 'YUCHI'},
              'basicInfo': {'giftPic': '/2018/b.png'},
            },
          ],
        },
      });
      final gifts = DouyuGiftCatalog.parseGiftList(body);
      expect(gifts.length, 2);
      final rocket = gifts['1005']!;
      expect(rocket.name, '超级火箭');
      expect(rocket.priceFen, 200000);
      expect(rocket.free, isFalse);
      expect(rocket.iconUrl, 'https://gfs-op.douyucdn.cn/dygift/1707/a.png');
    });

    test('parsePropConfig strips JSONP, skips gfs-test-op and marks free', () {
      const body =
          'DYConfigCallback({"error":0,"data":{"824":{"name":"粉丝荧光棒",'
          '"bimg":"https://gfs-test-op.douyucdn.cn/dygift/x.png",'
          '"pc_full_icon":"https://gfs-op.douyucdn.cn/dygift/1705/b.png"}}});';
      final props = DouyuGiftCatalog.parsePropConfig(body);
      expect(props.length, 1);
      final prop = props['824']!;
      expect(prop.name, '粉丝荧光棒');
      expect(prop.free, isTrue);
      expect(prop.priceFen, isNull);
      expect(prop.iconUrl, 'https://gfs-op.douyucdn.cn/dygift/1705/b.png');
    });

    test('parseRoomGifts reads betard room_gift table', () {
      final roomGift = {
        'gift': {
          '196': {
            'id': '196',
            'name': '火箭',
            'price': '50000',
            'unit': '2',
            'pc_icon': '1609/rocket.png',
            'gift_effect': '143',
          },
          '999': {
            'id': '999',
            'name': '鱼丸礼',
            'price': '100',
            'unit': '1',
            'pc_icon': '',
          },
        },
      };
      final gifts = DouyuGiftCatalog.parseRoomGifts(roomGift);
      expect(gifts.length, 2);
      expect(gifts['196']!.priceFen, 50000);
      expect(gifts['196']!.free, isFalse);
      expect(gifts['196']!.iconUrl, 'https://gfs-op.douyucdn.cn/dygift/1609/rocket.png');
      expect(gifts['196']!.effect, '143');
      expect(gifts['999']!.free, isTrue);
      expect(gifts['999']!.priceFen, isNull);
    });

    test('knownBackpackName resolves gfid=0 props missing from prop table', () {
      expect(DouyuGiftCatalog.knownBackpackName('3410'), '陪伴印章');
      expect(DouyuGiftCatalog.knownBackpackName('4096'), '钻粉月饼');
      expect(DouyuGiftCatalog.knownBackpackName('999999'), isNull);
      expect(DouyuGiftCatalog.knownBackpackName(null), isNull);
    });
  });
}
