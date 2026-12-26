# P2 音频验收与麦克风增益修复（2026-12-26）

## 已通过：扬声器输出

- PipeWire 1.6.2（运行时）+ WirePlumber + pipewire-pulse 均 active。
- `wpctl status`：Device `内置音频 [alsa]`，Sink `内置音频 Speaker playback`（vol 0.61），
  Source `内置音频 Stereo Microphones`（vol 1.00）。ALSA card 0 `OnePlus 8 Pro`。
- UCM 文件已装：`/usr/share/alsa/ucm2/OnePlus8Pro/{HiFi,DisplayPort}.conf`、
  `/usr/share/alsa/ucm2/conf.d/sm8250/OnePlus 8 Pro.conf`；播放器 16-bit speaker 规则
  来自 Nura overlay。
- `pw-play` 通过默认 Speaker playback 播放 2 秒 440Hz 测试音 → 用户确认听到，
  扬声器输出通过。

## 麦克风问题与修复：VA decimator 硬件增益

初始 UCM（Nura 原样）把 `VA_DEC0 Volume`/`VA_DEC1 Volume` 都设为 **108**
（dBscale min -84dB, step 1dB → +24dB），DMIC 路由是 DEC0=DMIC2、DEC1=DMIC1。
用 `pw-record --rate=48000` 双声道录音做测试：

- 108/软件输入 vol 1.0 的“静默”录音 RMS ~15544/16900，峰值 **32768 满幅**；
  频谱 60.5% 能量在 100–500Hz，16Hz/42Hz 低频显著。用户听到“全是高频噪音，只能
  分辨说话顿挫”，确认是**过载削波**，不是正常底噪。
- 软件音量 0.5 可把 RMS 降到 ~1490（10×），但峰值仍 4096（说明 ADC 之前已经
  削波，软件音量救不回来）。Nura UCM 108 注释是 30cm 说话峰值约 -22dBFS；
  我们的被测设备/距离下显然过载。
- 逐级调低 amixer 硬件抓取增益 `VA_DEC0/1 Volume`（numid 5/6），每步重录并让用户
  听回放：
  - 96（12dB）：人声更清楚但仍明显破音，语音 RMS ~12580，峰值仍 32768；
  - 84（0dB）：清楚很多但还有破音，RMS ~6200，峰值仍偶发 32768；
  - 78（-6dB）：好很多但仍有少量满幅样本（13 个），用户建议再降；
  - **74（-10dB）**：用户回放确认“人声清楚，没有明显破音，可以接受”，2 个满幅样本
    （可能为首尾瞬态），后段静音 RMS ~300。**最终采用。**
- 最终设置：`VA_DEC0 Volume=74`、`VA_DEC1 Volume=74`；PipeWire source volume 保持 1.0。
  其余 UCM 路由/音量不改。

### 持久化

- 手机上已直接修改 `/usr/share/alsa/ucm2/OnePlus8Pro/HiFi.conf` 的两行 `108`→`74`。
- 仓库 `build/apply-nura-device-overlay.sh` 安装 UCM 后也做同样 sed；这样 rebuild 生效。
- **2026-12-26 重启后已验证**：在新 DHCP 地址 192.168.7.140 SSH，up 3 min；
  重新打开 capture 触发 UCM 后，`amixer cget numid=5` 和 `numid=6` 精确显示
  `values=74`（不是 108）；source volume 1.0、sink 0.61，UCM 文件仍 74。
  `/proc/cmdline` 的 `androidboot.slot_suffix=_a` 确认仍在 Linux slot a。

## Nura 的通话校准文件能否用于普通录音？

用户提醒 Nura 有通话矫正文件。确实存在，但**不适用于普通录音**：

- 我们已安装 `oneplus-voicecal` 生成的 13 个文件到
  `/lib/firmware/oneplus-instantnoodlep/voice/`（topologies.bin + hs/spk × gsm/wcdma/lte
  × nb/wb），也安装了 `sdx55-callaudio` / `sdx55-callaudiod`。
- `sdx55-callaudio.py` 只有在 ModemManager 报告通话 `ringing-out/active/...` 时，
  才启用 `CS-Voice Capture Mixer VA_CODEC_DMA_TX_0` + `VA_AIF1_CAP Mixer DEC0/1`，
  设 `VA_DEC0/1 Volume=120`，打开 hostless CS-Voice PCM，并通过 sysfs：
  `q6core/topologies`、`q6cvp/tx_topology=0x1000bff1`、`rx_topology=0x1000bff2`、
  `cvd_v3=1`、`q6cvp/calibration=hs|spk-...-wb/nb.bin`。
- 这些是 **ADSP q6cvp vocproc 的通话拓扑 + OnePlus ACDB 的 Tx/Rx vocproc 校准**
  （回声消除/噪声处理等），由 modem 语音会话触发。普通录音走 PipeWire 的
  `hw:0,2` VA_CODEC_DMA_TX_0 到 `MultiMedia3 Mixer` 路径，**不经过 q6cvp**；
  这些校准不能直接拿来给普通 `pw-record` 使用。
- Nura `docs/audio.md` 只提 SLPI/ADSP 固件来源与无线耳机限制，没有额外录音降噪配置；
  `docs/patches.md` 说 3 个麦克风（VA macro + micbias）可用，但未提录音噪声/增益修复。
  因此本次噪声问题按“VA_DEC 硬件增益过高 + 削波”处理，而非调用通话校准。
- **通话路径验收仍待做**：需要实际拨号/接听测试，才能确认 OnePlus vocproc 校准与
  echo cancellation 是否生效（用上述 13 个文件和 sdx55-callaudio）。

## 实机当前状态 / 待办

- 2026-12-26：在手机 UCM 改到 74 后已得到用户听回放确认；`amixer` 中 mixer 当前 74。
- 重启后 UCM 自动重载为 74 已验证（见上）。
- 没有安装额外的普通录音应用（如 GNOME Sound Recorder）——验证使用的是 `pw-record`
  生成 WAV 并经 `pw-play` 回放。若后续装录音 App，需重新确认音量/清晰度。
- 呼叫音频与手机通话/SMS 随后已实测通过（`hs-lte-wb.bin` 校准生效，见
  [P2-CALL-SMS.md](P2-CALL-SMS.md)）；VoLTE 的 IMS 细节、休眠仍未逐项验证。
  指纹登记/fprintd 验证随后已通过（[P2-FINGERPRINT.md](P2-FINGERPRINT.md)），
  但 Phosh 锁屏没有指纹解锁入口。
- 旧候选 raw/sparse 镜像的 hashes 不含本次 UCM 修改/自动化补丁；需重打包。
