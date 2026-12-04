# V2-DEV-001 声音来源与许可

核对日期 2026-12-04。项目使用 Kenney 创作的 **Sci-fi Sounds 1.0**，官方素材页和压缩包内的许可说明均为 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。原包 SHA-256 为 `119340f351a5098ad814f78719438c0da355a9ce8a4c8a3af6a8d48aa3d49e04`，通过官方页面的免费下载入口取得。本地保留八个源文件和原许可，完整压缩包留在制作缓存。感谢 Kenney。 [官方素材页](https://kenney.nl/assets/sci-fi-sounds) · [作者授权说明](https://kenney.nl/support)

| 源文件（位于 `assets/source/audio/kenney/Audio`） | 成品（`game/content/audio`） | 处理 |
| --- | --- | --- |
| `spaceEngineLarge_002.ogg` | `thrust_core.wav` | 低频机身持续振动，叠加调制谐波和循环接缝交叉淡化 |
| `thrusterFire_003.ogg` | `thrust_shear.wav`、`thrust_ignite.wav` | 高出力射流层、阀门开启时的冲击和低频启动声 |
| `spaceEngineSmall_002.ogg` | `thrust_brake.wav` | 反推瞬态，叠加下滑的低频及排流噪声 |
| `computerNoise_000.ogg` | `cabin_air.wav` | 舱内风机循环，滤去高频后叠加慢速机械律动 |
| `doorOpen_002.ogg` | `servo_aim.wav` | 约四百毫秒的举枪执行机构声 |
| `laserLarge_003.ogg` | `beam_fire.wav` | 光束放电纹理，叠加短促的起音、低频冲击和衰减尾部 |
| `impactMetal_003.ogg` | `target_impact.wav` | 靶面金属冲击与短振铃 |
| `impactMetal_004.ogg` | `switch_tap.wav`、`flight_mode.wav`、`beam_cabin.wav` | 实体按键触点、飞控模式切换的机械纹理、舱内放电耦合到机架的共振 |
| 项目内生成 | `screen_confirm.wav` | 两个有独立包络的数字确认音 |

可编辑制作源为 `tools/build_audio.py` 和上述原音源。处理后用 `assets/processed/audio/tracks.json` 核对总长、峰值与每个成品的 SHA-256。使用 Python 3.14.7、NumPy 2.5.2、SciPy 1.18.1、FFmpeg 9.0.2 生成 48 kHz、16 位单声道 WAV。编译和运行游戏时可以使用已经生成的 `game/content/audio`。

## 原作和既有游戏参考入口

| 作品 | 可定位的正式参考 | 样板关注 |
| --- | --- | --- |
| 《机动战士高达 逆袭的夏亚》 | 官方 60 秒影片介绍（全段），官方 RX-93 设定页的作品与机体章节。 [官方 60 秒介绍](https://www.youtube.com/watch?v=nROZ4m2Hjd8) · [原作及机体](https://en.gundam.info/content/pgu-rx93/) | 舱体交互、推进、光束类战斗活动的原作语境 |
| 《机动战士高达 战斗行动 2》 | ν 高达第三周年官方开场影片（全段），ν 高达 DFF 型官方介绍页的战斗视频及「枪、盾、推进」相关段落。DFF 型是衍生机型。 [周年影片](https://www.youtube.com/watch?v=7Hu_NxokH3o) · [DFF 型战斗预告](https://www.youtube.com/watch?v=yMW_oN_BRjE) · [机体与武装](https://bo2.ggame.jp/en/info/?p=197387) | 机体结构声、起火时机、光束起音与尾音如何分工 |
| 《高达 EXVS2 Infinite Boost》 | 官方玩法宣传片的实战演示、官服 ν 高达页面「主射击」武装条目。 [官方游戏介绍](https://www.youtube.com/watch?v=DioJdmsaMyM) · [ν 高达机体与武装](https://web.vsmobile.jp/exvs2ib/ms_fighting/detail/DvWJaoK5eiQSrnzXUy-5kTQlTY-5DHTehycDdyliq48) | 高速机动中的动作辨识，短促且易区分的光束和喷口反馈 |

表中是可供后续听审定位的官方参考，本文未标记未经试听确认的逐秒音效。授权范围以各权利人条款为准，原作素材只列参考入口。EXVS 官方案例的游戏実況许可涵盖符合条件的玩家视频，素材再利用需另获授权。 [EXVS 官方政策](https://gundam-vs.jp/extreme/ac2ib/videopolicy/)
