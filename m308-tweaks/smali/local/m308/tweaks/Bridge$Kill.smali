.class Llocal/m308/tweaks/Bridge$Kill;
.super Ljava/lang/Object;
.source "Bridge.java"

.implements Ljava/lang/Runnable;


.field private final p:Ljava/lang/Process;


.method constructor <init>(Ljava/lang/Process;)V
    .locals 0

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Llocal/m308/tweaks/Bridge$Kill;->p:Ljava/lang/Process;

    return-void
.end method

# sleeps 120 s, then destroys the process; interrupted (and silent) when the command finished in time
.method public run()V
    .locals 3

    :try_start
    const-wide/32 v0, 0x1d4c0

    invoke-static {v0, v1}, Ljava/lang/Thread;->sleep(J)V

    iget-object v2, p0, Llocal/m308/tweaks/Bridge$Kill;->p:Ljava/lang/Process;

    invoke-virtual {v2}, Ljava/lang/Process;->destroy()V
    :try_end
    .catch Ljava/lang/Exception; {:try_start .. :try_end} :done

    :done
    return-void
.end method
