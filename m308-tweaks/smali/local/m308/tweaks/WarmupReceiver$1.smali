.class public Llocal/m308/tweaks/WarmupReceiver$1;
.super Ljava/lang/Object;
.implements Ljava/lang/Runnable;
.source "WarmupReceiver.java"

.field final this$0:Llocal/m308/tweaks/WarmupReceiver;
.field final val$context:Landroid/content/Context;

.method constructor <init>(Llocal/m308/tweaks/WarmupReceiver; Landroid/content/Context;)V
    .locals 0

    iput-object p1, p0, Llocal/m308/tweaks/WarmupReceiver$1;->this$0:Llocal/m308/tweaks/WarmupReceiver;
    iput-object p2, p0, Llocal/m308/tweaks/WarmupReceiver$1;->val$context:Landroid/content/Context;

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    return-void
.end method

.method public run()V
    .locals 15

    # AudioTrack variables
    # AudioAttributes: USAGE_MEDIA (1), CONTENT_TYPE_MUSIC (2)
    # AudioFormat: ENCODING_PCM_16BIT (2), CHANNEL_OUT_STEREO (12), 192000 Hz
    # MODE_STREAM (1)

    const/4 v8, 0x0
    const/4 v9, 0x0
    const/4 v10, 0x0

    :try_start
    # Create AudioAttributes
    # AudioAttributes.Builder builder = new AudioAttributes.Builder()
    #     .setUsage(AudioAttributes.USAGE_MEDIA)
    #     .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC);
    new-instance v0, Landroid/media/AudioAttributes$Builder;

    invoke-direct {v0}, Landroid/media/AudioAttributes$Builder;-><init>()V

    const/4 v1, 0x1  # USAGE_MEDIA = 1
    invoke-virtual {v0, v1}, Landroid/media/AudioAttributes$Builder;->setUsage(I)Landroid/media/AudioAttributes$Builder;

    move-result-object v0

    const/4 v1, 0x2  # CONTENT_TYPE_MUSIC = 2
    invoke-virtual {v0, v1}, Landroid/media/AudioAttributes$Builder;->setContentType(I)Landroid/media/AudioAttributes$Builder;

    move-result-object v0

    invoke-virtual {v0}, Landroid/media/AudioAttributes$Builder;->build()Landroid/media/AudioAttributes;

    move-result-object v0  # v0 = AudioAttributes

    # Create AudioFormat
    # AudioFormat.Builder builder = new AudioFormat.Builder()
    #     .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
    #     .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
    #     .setSampleRate(192000);
    new-instance v1, Landroid/media/AudioFormat$Builder;

    invoke-direct {v1}, Landroid/media/AudioFormat$Builder;-><init>()V

    const/4 v2, 0x2  # ENCODING_PCM_16BIT = 2
    invoke-virtual {v1, v2}, Landroid/media/AudioFormat$Builder;->setEncoding(I)Landroid/media/AudioFormat$Builder;

    move-result-object v1

    const v2, 0xC    # CHANNEL_OUT_STEREO = 12
    invoke-virtual {v1, v2}, Landroid/media/AudioFormat$Builder;->setChannelMask(I)Landroid/media/AudioFormat$Builder;

    move-result-object v1

    const v2, 0x2EE00  # 192000 Hz
    invoke-virtual {v1, v2}, Landroid/media/AudioFormat$Builder;->setSampleRate(I)Landroid/media/AudioFormat$Builder;

    move-result-object v1

    invoke-virtual {v1}, Landroid/media/AudioFormat$Builder;->build()Landroid/media/AudioFormat;

    move-result-object v1  # v1 = AudioFormat

    # Calculate buffer size: 192000 * 2 channels * 2 bytes * 0.4s = 307200 bytes
    # Use getMinBufferSize for safety
    const v2, 0x2EE00  # 192000
    const v3, 0xC      # CHANNEL_OUT_STEREO = 12
    const/4 v4, 0x2    # ENCODING_PCM_16BIT = 2
    invoke-static {v2, v3, v4}, Landroid/media/AudioTrack;->getMinBufferSize(III)I

    move-result v2  # v2 = minBufferSize

    # Create AudioTrack
    # new AudioTrack(audioAttributes, audioFormat, bufferSize, MODE_STREAM, AudioManager.AUDIO_SESSION_ID_GENERATE)
    new-instance v3, Landroid/media/AudioTrack;

    const/4 v4, 0x1  # MODE_STREAM = 1
    const/4 v5, 0x0  # AUDIO_SESSION_ID_GENERATE = 0

    invoke-direct {v3, v0, v1, v2, v4, v5}, Landroid/media/AudioTrack;-><init>(Landroid/media/AudioAttributes; Landroid/media/AudioFormat; III)V

    move-result-object v3  # v3 = AudioTrack

    # play()
    invoke-virtual {v3}, Landroid/media/AudioTrack;->play()V

    # Create silence buffer: 0.4s * 192000 * 2 * 2 = 307200 bytes
    const v4, 0x4B000  # 307200
    new-array v4, v4, [B  # byte array filled with zeros (default)

    # write(buffer, 0, buffer.length, WRITE_BLOCKING)
    const/4 v5, 0x0
    const v6, 0x4B000  # 307200
    const/4 v7, 0x0    # WRITE_BLOCKING = 0
    invoke-virtual {v3, v4, v5, v6, v7}, Landroid/media/AudioTrack;->write([BIIII)I

    move-result v4  # bytes written

    # stop()
    invoke-virtual {v3}, Landroid/media/AudioTrack;->stop()V

    # release()
    invoke-virtual {v3}, Landroid/media/AudioTrack;->release()V

    :try_end
    .catch Ljava/lang/Exception; {:try_start .. :try_end} :catch_exc

    :catch_exc
    move-exception v8
    # Catch all exceptions - silently ignore

    return-void
.end method

