# 집 그림 이미지 생성 프롬프트

부록 A(⑤~⑧)의 동네 그림과 같은 화풍으로 만든다. 동네 그림을 만든 대화창에서 이어서 만들면 화풍이 잘 맞는다.
만든 원본은 `art/bg/src/`에 넣으면 된다. 그 뒤 좌표 맞추기와 코드 연결은 Claude가 한다.

---

## ⑨ 빈 방 (홈·아침·저녁·밤 화면 배경)

가구는 하나도 넣지 않는다. 침대·책상까지 전부 꾸미기 아이템(⑪)으로 따로 만들어서 게임이 그 위에 그린다.

- 파일: `art/bg/src/room_day.webp`
- 비율: **1:1 정사각형**
  - 방 화면은 가로 340, 세로 250~300 정도라서 위아래를 조금씩 잘라 쓴다.
- 꼭 지킬 것:
  - 바닥 선은 그림 높이의 약 70% 지점, 완전히 수평.
  - 창문은 벽 가운데 위쪽.
  - 가구는 하나도 없어야 한다. 벽·창문·바닥만 있다.

```
Same pixel art style and palette as the neighborhood backgrounds. Square 1:1 pixel art game background: front-facing interior view of a completely EMPTY tiny Korean studio apartment room (one-room 원룸), ready to be furnished in a room decorating game. 16-bit retro style, limited palette of about 32 colors, crisp hard pixel edges, no anti-aliasing, flat shading with simple highlights.

Composition (flat front view, like a stage):
- Back wall fills the upper 70% of the image; wooden floor fills the bottom 30%. The floor line is perfectly horizontal and runs across the whole width.
- Center of the back wall, in the upper half: one window with a simple white frame showing a soft blue sky and a hint of neighborhood rooftops. No curtains.
- Plain warm cream wall with a thin white baseboard, a small power outlet and a light switch. Wooden plank floor.
- Absolutely no furniture and no objects: no bed, no desk, no chair, no shelves, no rug, no plants, no posters, no lamp.

Mood: warm afternoon light coming in through the window making a soft bright patch on the floor, cute and cozy even though empty. No characters, no people, no animals. No readable text, letters or logos anywhere.
```

**저녁·밤 버전 (선택)**

저녁과 밤은 지금처럼 코드로 색을 칠해도 된다. 따로 만들면 창밖이 더 예쁘다.
- 파일: `art/bg/src/room_eve.webp`, `room_night.webp`
- 스탠드 불빛은 책상 아이템에 달린 것이라 밤 그림에는 넣지 않는다. 불빛은 게임이 그린다.

```
Same empty room, same layout, same camera and same pixel art style. Change only the time to early evening: orange-pink sunset sky in the window, warm golden light stretching across the floor. Still completely empty, no furniture. No characters, no text.
```

```
Same empty room, same layout, same camera and same pixel art style. Change only the time to late night: dark navy sky with a small moon and a few stars in the window, the room dim and bluish, soft moonlight on the floor under the window. Still completely empty, no furniture, no lamp. No characters, no text.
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
   - 빈 방 그림 위에 꾸미기 아이템 그림을 겹쳐 그린다.
   - 침대·책상도 꾸미기 칸으로 추가한다. 자리는 고정(침대 왼쪽, 책상 오른쪽)이고 모양만 바뀐다.
   - 저녁 물건 놓는 자리(베개·책상 위·바닥)는 놓인 침대·책상 그림에 맞춘다.
3. 벽지·바닥 꾸미기는 그림 한 장으로는 색을 바꾸기 어렵다. 방법은 둘 중 하나:
   - (a) "방 테마"로 묶는다. 같은 구도로 벽지·바닥만 바꾼 그림을 3~4장 더 만든다.
   - (b) 그림 위에 색을 덧칠하는 쉬운 방식으로 한다.
4. 집 앞: `data/maps/ch1_town.json`의 `home` 장소에 그림과 뒤질 곳 좌표를 맞춘다.

---

## ⑪ 꾸미기 아이템 (따로따로, 배경 없이)

방 그림을 이미지로 바꾸면 꾸미기 아이템도 같은 화풍의 그림이어야 어울린다. 코드로 그린 것과 섞으면 따로 논다.

만드는 방법:

- **종류별로 한 장(시트)씩** 만든다. 침대 4개를 한 장에 나란히 두는 식이다.
  - 같은 장 안에서 크기와 화풍이 맞춰진다.
  - 침대·책상·커튼·벽 장식·선반·고양이 가구·러그·화분, 8장이면 끝난다.
- 이미지 생성기는 투명 배경을 잘 못 만든다. 그래서 배경은 **단색 마젠타(#FF00FF)**로 한다.
  - 마젠타는 Claude가 `tools/import_art.gd`에서 지우고, 한 개씩 잘라서 `art/decor/<id>.png`로 저장한다.
- 정면 시점, 바닥 그림자 없음, 아이템끼리 넉넉히 띄우기.
- 파일: `art/bg/src/decor_<종류>.webp`

모든 프롬프트 앞에 아래 공통 문장을 붙인다:

```
Same pixel art style and palette as the room background. Pixel art sprite sheet of separate furniture/decor items for a cozy room decorating game, flat front view, 16-bit retro style, crisp hard pixel edges, no anti-aliasing, dark ink outline around every item. Items arranged in one horizontal row with wide empty space between them, all at the same scale as each other. Solid flat magenta background (#FF00FF) everywhere behind the items, no floor, no cast shadows, no text, no characters, no animals.
```

**침대** (`decor_bed.webp`). 방 왼쪽에 놓인다. 베개가 왼쪽 끝에 오게 그린다. 아래 선을 맞춘다.
```
Items, left to right, all standing on the same baseline, each about the same width: 1) a simple low wooden single bed with a white pillow on the left end and a light blue blanket, 2) a cozy bed with a mint quilted blanket and a pastel pink pillow, 3) a white princess-style bed with a frilly pink canopy-free headboard and a strawberry-pattern blanket, 4) a dark wood bed with a cat-ear shaped headboard and a yellow blanket with paw prints. In every bed the pillow is at the left end and the top of the blanket is flat so a small item can be placed on it.
```

**책상** (`decor_desk.webp`). 방 오른쪽에 놓인다. 책상 위가 평평하고 비어 있는 곳이 있어야 한다. 저녁에 물어 온 물건을 올려놓는 자리다. 아래 선을 맞춘다.
```
Items, left to right, all standing on the same baseline, each about the same width: 1) a small plain wooden desk with a gray laptop and a mug, 2) a white desk with a desk lamp, a small cactus and stacked books, 3) a mint desk with a retro computer monitor and pastel stationery, 4) a low wooden desk with a cushion chair and a cat-shaped lamp. The left half of every desktop is flat and empty so a small item can be placed on it. Draw the desk lamp turned off.
```

**커튼** (`decor_window.webp`). 창문 양옆 커튼과 위 덮개(밸런스)를 한 세트로 그린다.
```
Items, left to right: 1) cheerful yellow curtains tied back on both sides with a scalloped valance on top, 2) soft mint green curtains with the same shape, 3) pink lace curtains with a frilly edge. Each set is drawn as if framing an invisible window (empty magenta gap in the middle).
```

**벽 장식** (`decor_wall.webp`)
```
Items, left to right: 1) a plain job-listing paper poster with a red header bar and gray lines (no readable text), 2) a cute pink poster with a black cat silhouette, 3) a round blue wall clock shaped like a fish, 4) a small wooden picture frame with a tiny drawing of a person and an orange cat on grass.
```

**선반** (`decor_shelf.webp`)
```
Items, left to right: 1) a short wall-mounted wooden shelf with colorful books and a tiny potted plant, 2) a drooping string of round fairy lights in pastel colors (draw a lit version), 3) a garland of small triangle flags in yellow, mint, pink and blue on a string.
```

**고양이 가구** (`decor_furniture.webp`). 바닥에 놓는 것들이라 아래 선을 맞춘다.
```
Items, left to right, all standing on the same baseline: 1) a sisal rope cat scratching post with a small wooden base and a dangling toy ball, 2) a pink cat hideout house shaped like a cat head with two ears and a round dark entrance, 3) a tall two-level mint cat tower with sisal posts, a pink cushion on the top platform where a cat can sit, and a dangling toy. The cat tower is the tallest, about 2.5 times the height of the scratching post.
```

**러그** (`decor_rug.webp`). 바닥에 깔린 모습이라 납작한 타원으로 그린다.
```
Items, left to right, seen from a low front angle so they look like flat wide ovals on the floor: 1) a round yellow rug with a darker yellow ring pattern, 2) a light blue rug shaped like a fish with a tail and simple scale lines, 3) a pink rug shaped like a cat paw with four small toe beans.
```

**화분** (`decor_plant.webp`). 바닥에 놓는 것들이라 아래 선을 맞춘다.
```
Items, left to right, all standing on the same baseline in small terracotta pots: 1) a small round cactus with one pink flower, 2) a leafy monstera with three split leaves, 3) a tall sunflower with a big yellow bloom.
```

**벽지·바닥** (⑨ 빈 방 그림의 변형). 같은 대화창에서 ⑨를 만든 다음 이어서 만든다. 파일: `room_<테마>.webp`
```
Same room, same layout, same camera and same pixel art style. Change only the wallpaper to <A> and the floor to <B>. Keep the window in exactly the same position. Still completely empty, no furniture. No characters, no text.
```
- `mint`: A = mint green wallpaper with small white polka dots / B = light mint vinyl floor
- `pink`: A = strawberry-milk pink check wallpaper / B = fluffy pink carpet
- `sky`: A = pale sky blue wallpaper with tiny white stars / B = cream and beige check tiles
- `paw`: A = cream wallpaper with tiny paw print pattern / B = warm wooden floor

이 경우 꾸미기 화면의 "벽지"·"바닥" 두 칸은 "방 테마" 한 칸(5가지)으로 합친다.

---

## ⑫ 뒷골목 (낮 탐험 장소)

(적용 완료) 까망이와 복실이(큰 개)가 있는 곳이다.

- 파일: `art/bg/src/alley.webp`
- 비율: **9:16 세로**. 다른 장소 그림(⑤~⑧, ⑩)과 같은 규격이다.
- 위쪽 약 1/5과 맨 아래 조금은 게임에서 잘린다. 중요한 물건은 가운데 높이에 둔다.
- 고양이가 뒤질 곳 4개가 따로따로 잘 보여야 한다:
  - 쓰레기통: 왼쪽 아래
  - 자전거: 가운데 왼쪽 아래
  - 박스 더미: 가운데 오른쪽 아래
  - 지붕 위: 오른쪽 위. 점프로만 닿는 높은 곳이다.
- 오른쪽 끝 바닥은 비워 둔다. 까망이가 서는 자리다.
- 그늘진 곳이다 (폭염 날 쉼터).

```
Same pixel art style and palette as the neighborhood backgrounds. Vertical 9:16 close-up at street level of a narrow, shady back alley between old Korean low-rise villas (빌라), a quiet stray-cat hangout. 16-bit retro style, crisp hard pixel edges, no anti-aliasing, flat front view.

Clearly readable objects a cat can search, standing on the ground in the lower half of the picture, with empty space between them:
- Bottom left: a round dented metal trash can with its lid slightly open, a tied garbage bag beside it.
- Bottom center-left: an old blue bicycle with a front basket leaning against the wall, with a visible gap underneath.
- Bottom center-right: a messy stack of three or four brown cardboard boxes, one open.
- Upper right, at about 40 percent from the top: a low orange-tiled shed roof sticking out from the wall, with a flat edge where a cat could jump up and sit.
- Bottom right corner: empty ground, nothing there.

Background: weathered brick and plaster walls, air conditioner outdoor units, gas pipes and a gas meter, a small barred window with a warm light, tangled electric wires above, a few weeds in the cracks, a strip of bright sky and sunny street visible at the far end of the alley.

Leave the foreground center ground open for a cat character, plain gray asphalt. The whole alley is in soft cool shade, with a little sunlight coming from the far end. Cozy and a bit mysterious, not scary or dirty. Keep the top fifth of the picture simple (walls, wires, sky). No people, no animals, no readable text, letters or logos.
```

---

## ⑬ 장소 확대 그림의 날씨 버전

**적용 완료 12장. 남은 것: `fishshop_snow`, `rooftop_snow`** (없는 동안은 코드 효과로 나옴)

맑은 날 그림을 **첨부하고** 아래 프롬프트를 넣는다. 장소마다 프롬프트는 같다.

- 물건 위치가 그대로여야 한다. 누르는 자리를 같이 쓴다.
- 비율·구도도 그대로 (9:16 세로).
- 첨부할 그림: `art/bg/src/<장소>.webp`
- 파일 이름: `art/bg/src/<장소>_<날씨>.webp` (예: `alley_rain.webp`). 넣고 import 하면 자동으로 쓰인다. 없는 것은 맑은 날 그림 + 효과로 나온다.

| 순서 | 날씨 | 필요한 장소 | 이유 |
|---|---|---|---|
| 1 | 비 `rain` | home, alley, board, store, fishshop (5장) | 챕터 1에도 나옴. 옥상은 비 오면 못 가서 필요 없음 |
| 2 | 눈 `snow` | home, alley, board, store, fishshop, rooftop (6장) | 겨울 일상 모드 |
| 3 | 폭염 `heat` | home, board, rooftop (3장) | 땡볕인 곳만. 나머지는 그늘이라 효과로 충분 |

**비**
```
Edit the attached pixel art image. Keep exactly the same scene, camera, composition, aspect ratio and pixel art style. Every object must stay in exactly the same position, size and shape. Change only the weather to a rainy day: gray-blue overcast sky instead of blue sky, darker and cooler colors, wet shiny ground with small puddles reflecting the surroundings, water dripping from roofs, awnings and pipes, darker wet walls, windows and lamps glowing warm. Do not draw rain streaks in the air. Keep every searchable object clearly visible and readable, not too dark. No people, no animals, no readable text.
```

**눈**
```
Edit the attached pixel art image. Keep exactly the same scene, camera, composition, aspect ratio and pixel art style. Every object must stay in exactly the same position, size and shape. Change only the weather to a snowy winter morning: pale gray-blue sky, soft white snow covering the whole ground, a thin layer of snow on top of roofs, walls, ledges, pipes and on top of every object, small icicles under the edges, plants lightly dusted with snow, soft cool light with warm glowing windows. The snow on the ground is smooth and untouched, with no footprints. Do not draw falling snowflakes in the air. Keep every searchable object clearly visible and not buried. No people, no animals, no readable text.
```

**폭염**
```
Edit the attached pixel art image. Keep exactly the same scene, camera, composition, aspect ratio and pixel art style. Every object must stay in exactly the same position, size and shape. Change only the weather to a scorching midsummer noon: very bright pale-yellow sky, strong direct sunlight, short hard shadows, warm bleached colors, dry ground with a bright glare, slightly drooping plants. Do not draw heat waves in the air. Keep every searchable object clearly visible. No people, no animals, no readable text.
```
