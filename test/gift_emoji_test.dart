import 'package:flutter_test/flutter_test.dart';
import 'package:pure_live/common/utils/gift_emoji.dart';

void main() {
  group('giftEmojiForName', () {
    test('matches Douyu backpack props and specific names before single chars', () {
      expect(giftEmojiForName('陪伴印章'), '🔖');
      expect(giftEmojiForName('钻粉月饼'), '🥮');
      expect(giftEmojiForName('粉丝荧光棒'), '🔦');
      expect(giftEmojiForName('棒棒糖'), '🍭');
      expect(giftEmojiForName('辣条'), '🌶️');
      expect(giftEmojiForName('粉丝团灯牌'), '🏮');
      expect(giftEmojiForName('赞'), '👍');
      expect(giftEmojiForName('稳'), '👍');
      expect(giftEmojiForName('牛哇牛哇'), '🐮');
      expect(giftEmojiForName('烟花'), '🎆');
    });

    test('keeps existing generic rules and falls back to gift box', () {
      expect(giftEmojiForName('超级火箭'), '🚀');
      expect(giftEmojiForName('办卡'), '💳');
      expect(giftEmojiForName('弱鸡'), '🐔');
      expect(giftEmojiForName('玫瑰'), '🌹');
      expect(giftEmojiForName(''), '🎁');
      expect(giftEmojiForName(null), '🎁');
      expect(giftEmojiForName('未知礼物'), '🎁');
    });
  });
}
