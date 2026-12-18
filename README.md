# crazy

Roblox / Delta 용 스크립트. 소스와 검사는 비공개 저장소에 있고, 여기는
실행기가 바로 읽어가는 사본이다.

## 쓰는 법

Delta 에 이 한 줄만 붙여넣고 실행한다.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Heonju015/crazy/main/crazyparty.lua"))()
```

안 뜨면 먼저 이걸로 실행기 상태부터 본다.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/Heonju015/crazy/main/probe.lua"))()
```

`probe` 는 실행기 이름, 어떤 기능이 있는지, 메뉴를 화면 어디에 붙일 수 있는지를
화면과 콘솔 양쪽에 찍는다. 그것도 안 뜨면 실행기가 스크립트를 아예 안 돌리고
있는 것이다.

## 게임 고유 이름은 들어 있지 않다

여기 있는 동작은 전부 Roblox 엔진이나 실행기 API 다. 특정 게임의 RemoteEvent
이름이나 좌표는 한 줄도 없다 — 그건 게임 밖에서 확인할 수 없는 값이라, 넣었다면
추측이고 추측한 이름은 아무것도 안 쏜다. 필요한 이름은 스크립트의 「덤프」 탭이
네 세션에서 직접 읽어온다.

기본 공격 방식은 **도구 휘두르기**라서 채울 이름 없이 바로 돈다.
