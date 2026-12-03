# Ada 기본 문법과 프로젝트 구조

이 프로젝트는 가상 레이더 관측값을 만들어 공유 저장소에 넣고, 콘솔에 항적의 방위각과 거리를 표시합니다.

## 궁금한 것부터 찾기

| 알고 싶은 것 | 열어 볼 곳 | 확인할 항목 |
|---|---|---|
| 어떤 외부 패키지가 필요한가? | [alire.toml](alire.toml) | `[[depends-on]]`에 직접 의존하는 Alire 패키지와 버전 조건이 나옵니다. 현재 프로젝트에는 이 항목이 없습니다.[^alire] |
| 간접 의존성까지 어떻게 보나? | 프로젝트 루트에서 `alr with --tree` | Alire가 해결한 의존성 트리를 표시합니다. 직접 선언한 의존성만 보려면 `alr with`를 실행합니다.[^alire] |
| 이 소스는 어떤 Ada 코드를 참조하나? | 각 `.ads`, `.adb`의 파일 상단 | `with`에 명시된 유닛을 확인합니다. [메인](src/ada_practice.adb)은 표준 라이브러리 `Ada.Real_Time`과 프로젝트 내부의 `Radar.Simulator`, `Radar.Tracks` 등을 참조합니다.[^packages] |
| 빌드는 어디서 시작하고 결과는 어디에 생기나? | [ada_practice.gpr](ada_practice.gpr) | `Main`은 `ada_practice.adb`, `Source_Dirs`는 `src/`입니다. 중간 파일은 `Object_Dir`의 `obj/`, 실행 파일은 `Exec_Dir`의 `bin/`에 생성됩니다.[^gpr] |
| 실행하면 어느 코드를 먼저 보나? | [ada_practice.adb](src/ada_practice.adb) | `procedure Ada_Practice`가 메인입니다. 선언부에 수집 태스크가 있고, 마지막 `begin` 아래에 관측값을 기다리고 출력하는 루프가 있습니다. |
| 패키지에 어떤 타입과 함수가 있나? | [radar.ads](src/radar.ads), [radar-tracks.ads](src/radar-tracks.ads) | `.ads`는 패키지 명세입니다. 공개 선언에서 호출 가능한 기능을 찾고, `private` 부분에서 숨겨진 상태를 확인합니다.[^packages] |
| 값이 어떻게 계산되고 공유되나? | [radar-simulator.adb](src/radar-simulator.adb), [radar-tracks.adb](src/radar-tracks.adb) | `.adb`에서 구현을 확인합니다. `Observe`는 가상 관측값을 만들고, `Publish`는 최신 관측값을 저장합니다. |

GNAT 기본 파일명 규칙에 따라 자식 패키지 `Radar.Tracks`는 `radar-tracks.ads`와 `radar-tracks.adb`에 있습니다. `Radar`의 공통 타입은 `radar.ads`에서 찾을 수 있습니다.[^packages]

## 이 프로젝트의 실행 흐름

1. 메인의 `Collect_Observations` 태스크가 `delay until`로 예정 시각을 기다립니다.[^tasking]
2. `Radar.Simulator.Observe`로 관측값을 만들고, `Tracks.Publish`로 보호 객체에 저장합니다.
3. 메인 루프의 `Wait_For_Update`는 새 관측값이 들어오거나 저장소가 닫힐 때까지 기다립니다. 새 값이 들어오면 `Display`가 콘솔에 출력합니다.[^tasking]

## Ada 기본 문법 빠른 참조

| 문법 | 읽는 법 |
|---|---|
| `-- 주석` | 줄 끝까지 주석입니다. Ada 식별자와 키워드는 대소문자를 구분하지 않습니다.[^ada] |
| `Next_Update : Time := Clock;` | `Time` 타입의 변수를 선언하고 `Clock`의 반환값으로 초기화합니다. `constant`를 붙이면 상수입니다.[^ada] |
| `:=`, `=`, `/=` | 순서대로 대입, 같음 비교, 다름 비교입니다. `=>`는 `Failed => True`처럼 이름을 지정해 인수를 전달할 때도 씁니다.[^subprograms] |
| `type Degrees is range 0 .. 359;` | 범위를 지정한 새 정수 타입을 정의합니다. `subtype`은 기존 타입을 바탕으로 값의 범위 등을 제한할 때 씁니다.[^ada] |
| `record ... end record`, `array (Track_Id) of Track` | 레코드는 여러 필드를 묶습니다. 이 배열은 `Track_Id` 범위로 인덱싱하며 각 원소가 `Track`입니다.[^ada] |
| `procedure Display (...)`, `function Observe (...) return Scan` | 프로시저는 반환값 없이 작업을 수행하고, 함수는 지정한 타입의 값을 반환합니다. `out`은 호출자에게 값을 돌려주는 매개변수 모드입니다.[^subprograms] |
| `is ... begin ... end`, `declare ... begin ... end` | 서브프로그램의 `is`와 `begin` 사이에는 선언을 둡니다. 실행 중첩 블록에서는 `declare`로 지역 변수를 선언할 수 있습니다.[^ada] |
| `if ... then ... elsif ... else ... end if;` | 조건에 따라 분기합니다. `for Id in Value.Items'Range loop ... end loop;`는 배열의 인덱스 범위를 순회합니다.[^ada] |
| `Natural'Image (Value.Sequence)` | `'Image`는 값을 문자열로 바꿉니다. `'Range`는 배열의 인덱스 범위를 얻을 때 쓸 수 있습니다.[^ada] |
| `with Ada.Text_IO;`와 `use Ada.Text_IO;` | `with`로 유닛을 참조합니다. `use`가 있으면 `Ada.Text_IO.Put_Line`을 `Put_Line`으로 쓸 수 있습니다.[^packages] |
| `task body`, `protected type`, `entry ... when ...` | 태스크는 독립적으로 실행되는 작업이고, 보호 객체는 공유 상태 접근을 제어합니다. 보호 객체의 `entry`는 `when` 조건이 참이면 호출을 처리합니다.[^tasking] |

## Docker로 로컬 개발

1. Docker Desktop을 열고 WSL 터미널에서 프로젝트 폴더로 이동합니다.

   ```bash
   cd /home/ghkang/dev/company/ada-practice
   ./dev.sh
   ```

2. **↑/↓**와 **Enter**로 항목을 고르거나 단축키를 누릅니다. **2**로 시작하고 **3**으로 중지합니다. 처음 시작할 때는 개발 이미지도 빌드합니다. 상단에는 현재 상태가, 하단에는 최근 작업 결과가 표시됩니다.[^compose-status]
3. **L**을 누르면 로그를 실시간으로 볼 수 있습니다. **/**로 검색어를 입력하고 **Enter**를 누르면 해당 문구를 포함한 줄만 표시합니다. **C**를 누르면 필터가 풀리고, **Q** 또는 **Ctrl+C**로 메뉴에 돌아갑니다. Ada 소스를 저장하면 컨테이너가 다시 빌드하고 예제를 실행합니다.[^compose-status]
4. **C**는 컴파일, **B**는 이미지 빌드입니다. 작업이 끝나면 결과가 표시되고, 출력 내용이 있으면 **D**로 마지막 12줄을 볼 수 있습니다. **Q**로 메뉴를 닫습니다.

- **시작·재시작** 후 표시된 개발 URL을 열면 Ada 관측 로그를 브라우저에서 볼 수 있습니다. 기본 주소는 `http://127.0.0.1:5173/`입니다. 포트가 겹치면 `ADA_DEV_PORT=5174 ./dev.sh start`처럼 바꿉니다.
- **컴파일**은 `.local/artifacts/ada_practice`에 컨테이너용 Linux 실행 파일을 저장합니다.
- **이미지 빌드**는 `ada-practice-dev:latest` 이미지를 만들고 `.local/artifacts/ada-practice-dev.tar.gz`에도 저장합니다.[^image-save]

메뉴에서 **X**를 누르고 **y**와 **Enter**로 확인하면 이 프로젝트의 로컬 컨테이너, 네트워크, 볼륨(`ada-practice-build`)을 삭제합니다.[^compose-down]

| 하고 싶은 일 | 명령 |
|---|---|
| 명령 목록을 열고 실행 | `./dev.sh` |
| 예제를 한 번만 빌드하고 실행 | `./dev.sh run` |
| 컴파일만 확인 | `./dev.sh compile` |
| 컨테이너 상태 확인 | `./dev.sh status` |
| 개발 컨테이너에서 Bash 열기 | `./dev.sh shell` |
| 컨테이너와 네트워크 제거 | `./dev.sh remove` |
| 로컬 Docker 데이터 초기화 | `./dev.sh reset` |

Docker Desktop의 **Containers**에서 `ada-practice`를 찾습니다. **Volumes**의 검색창에는 `ada-practice-build`를 입력합니다. 소스는 작업 폴더에서 읽고, 컴파일 결과는 이 이름 있는 볼륨 하나에 저장합니다. `./dev.sh volumes`로 터미널에서도 확인할 수 있습니다. 중지하거나 컨테이너를 제거한 뒤에도 해당 볼륨을 재사용합니다.[^docker]

## WSL에서 Alire로 직접 빌드와 실행

Alire가 설치된 WSL 터미널에서 아래 명령을 순서대로 실행합니다.[^alire]

```bash
cd /home/ghkang/dev/company/ada-practice
alr build
alr run
```

[^alire]: [Alire 공식 문서 – 의존성 관리와 시작하기](https://alire.ada.dev/docs/)
[^gpr]: [AdaCore GPR 사용자 가이드 – 첫 프로젝트](https://docs.adacore.com/live/wave/gprbuild/html/gpr_user_guide/first_project.html)
[^packages]: [AdaCore Introduction to Ada – 모듈과 패키지](https://learn.adacore.com/courses/intro-to-ada/chapters/modular_programming.html)
[^ada]: [AdaCore Introduction to Ada – 기본 문법, 타입, 배열, 레코드](https://learn.adacore.com/courses/intro-to-ada/index.html)
[^subprograms]: [AdaCore Introduction to Ada – 프로시저와 함수](https://learn.adacore.com/courses/intro-to-ada/chapters/subprograms.html)
[^tasking]: [AdaCore Introduction to Ada – 태스크와 보호 객체](https://learn.adacore.com/courses/intro-to-ada/chapters/tasking.html)
[^docker]: [Docker Compose – 이름 있는 볼륨](https://docs.docker.com/reference/compose-file/volumes/), [Docker Desktop – 볼륨 조회와 검색](https://docs.docker.com/desktop/use-desktop/volumes/)
[^compose-status]: [Docker Compose – 컨테이너 상태](https://docs.docker.com/reference/cli/docker/compose/ps/), [Docker Compose – 서비스 로그](https://docs.docker.com/reference/cli/docker/compose/logs/)
[^compose-down]: [Docker Compose – 프로젝트 제거와 볼륨 삭제](https://docs.docker.com/reference/cli/docker/compose/down/)
[^image-save]: [Docker 공식 문서 – 이미지 아카이브 저장](https://docs.docker.com/reference/cli/docker/image/save/)
