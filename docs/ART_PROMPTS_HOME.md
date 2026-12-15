# 집 그림 이미지 생성 프롬프트

부록 A(⑤~⑧)의 동네 그림과 같은 화풍으로 만든다. 동네 그림을 만든 대화창에서 이어서 만들면 화풍이 잘 맞는다.
만든 원본은 `art/bg/src/`에 넣으면 된다. 그 뒤 좌표 맞추기와 코드 연결은 Claude가 한다.

---

## ⑨ 집사 방 (홈·아침·저녁·밤 화면 배경)

- 파일: `art/bg/src/room_day.webp`
- 비율: **1:1 정사각형**
  - 방 화면은 가로 340, 세로 250~300 정도라서 위아래를 조금씩 잘라 쓴다.
- 꼭 지킬 것:
  - 가운데 바닥은 비워 둔다. 집사와 고양이가 여기 선다.
  - 바닥 선은 그림 높이의 약 70% 지점.
  - 침대 머리(베개)는 왼쪽, 책상은 오른쪽.
  - 커튼·러그·화분·선반·벽 포스터는 넣지 않는다. 꾸미기 아이템이라 게임에서 위에 그린다.

```
Same pixel art style and palette as the neighborhood backgrounds. Square 1:1 pixel art game background: front-facing interior view of a tiny, cozy Korean studio apartment room (one-room 원룸) where a young job-seeker lives with a cat. 16-bit retro style, limited palette of about 32 colors, crisp hard pixel edges, no anti-aliasing, flat shading with simple highlights.

Composition (flat front view, like a stage):
- Back wall fills the upper 70% of the image; wooden floor fills the bottom 30%. The floor line is perfectly horizontal.
- Left side: a low single bed with a fluffy pillow at the far left and a soft pastel blanket, a small bedside stool.
- Center of the back wall: one window with a simple frame showing a soft blue sky and a hint of neighborhood rooftops. No curtains.
- Right side: a small wooden desk with a laptop, a mug and a desk lamp, a simple chair tucked in.
- The center of the floor in front of the window must stay EMPTY and uncluttered: two characters will stand there.
- Plain warm cream wall with a thin baseboard, slightly worn but clean and lived-in, a few tiny details (a power outlet, a phone charger cable, a small calendar-free corkboard with nothing pinned).

Mood: warm afternoon light coming in through the window, gentle soft shadows, cute and slightly humble, slice-of-life. No curtains, no rug, no plants, no shelves, no posters. No characters, no people, no animals. No readable text, letters or logos anywhere.
```

**밤 버전 (선택)**

밤은 지금처럼 코드로 어둡게 칠할 수도 있다. 따로 만들면 더 예쁘다. 파일: `art/bg/src/room_night.webp`

```
Same room, same layout, same camera and same pixel art style. Change only the time to late night: dark navy sky with a small moon and a few stars in the window, the room lit only by the warm yellow desk lamp and the cool blue glow of the laptop screen, soft pools of light and deep cozy shadows. Keep every piece of furniture in exactly the same position. Center floor stays empty. No characters, no text.
```

**저녁 버전 (선택)**

파일: `art/bg/src/room_eve.webp`

```
Same room, same layout, same camera and same pixel art style. Change only the time to early evening: orange-pink sunset sky in the window, warm golden light stretching across the floor, slightly longer soft shadows. Keep every piece of furniture in exactly the same position. Center floor stays empty. No characters, no text.
```

---

## ⑩ 우리 집 앞 (탐험 시작 장소)

- 파일: `art/bg/src/home.webp`
- 비율: **9:16 세로**. ⑤~⑧ 장소 그림과 같은 규격이다.
- 고양이가 뒤질 곳 4개가 잘 보여야 한다:
  - 화분: 왼쪽 아래
  - 우편함: 왼쪽 가운데
  - 재활용 상자: 오른쪽 아래
  - 담장 위: 오른쪽 가운데. 점프로만 닿는 높은 곳이다.

```
Same pixel art style and palette as the neighborhood backgrounds. Vertical 9:16 close-up of the front of the player's home at street level: the small green metal gate and short front steps of an old two-story Korean house (다세대 주택) in a narrow alley, the cozy starting point of a cat's daily adventure.

Clearly readable objects a cat can search, spread out with space between them:
- Bottom left: a group of clay flower pots with small green plants and one tipped-over empty pot.
- Middle left, beside the gate: a dented metal mailbox mounted on the wall, slightly open, a few blank envelopes peeking out.
- Bottom right: a recycling box overflowing with flattened cardboard and plastic bottles.
- Middle right: a low red-brick fence wall with a flat top ledge where a cat could jump up and sit, a little ivy hanging over it.
- Background: a warm light in the house window above the gate, a laundry pole, an electric pole with wires, the alley continuing toward the neighborhood.

Leave open ground in the foreground center for a cat character. Bright clear morning, soft blue sky, warm cute slice-of-life mood. No people, no animals, no readable text, letters, house numbers or logos.
```

---

## 넣은 뒤 할 일 (Claude)

1. `tools/import_art.gd`로 크기를 맞춘다.
2. 집사 방:
   - 코드로 그리던 침대·책상·창문을 이 그림으로 바꾼다.
   - 저녁 물건 놓는 자리(베개·책상·바닥)를 그림에 맞춘다.
   - 커튼·러그·화분·선반·벽 장식·고양이 가구는 지금처럼 그림 위에 그린다.
3. 벽지·바닥 꾸미기는 그림 한 장으로는 색을 바꾸기 어렵다. 방법은 둘 중 하나:
   - (a) "방 테마"로 묶는다. 같은 구도로 벽지·바닥만 바꾼 그림을 3~4장 더 만든다.
   - (b) 그림 위에 색을 덧칠하는 쉬운 방식으로 한다.
4. 집 앞: `data/maps/ch1_town.json`의 `home` 장소에 그림과 뒤질 곳 좌표를 맞춘다.
