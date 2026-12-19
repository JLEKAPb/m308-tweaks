.class Llocal/m308/tweaks/PowerTileService$Task;
.super Ljava/lang/Object;
.source "PowerTileService.java"

.implements Ljava/lang/Runnable;


.field private final click:Z

.field private final svc:Llocal/m308/tweaks/PowerTileService;


.method constructor <init>(Llocal/m308/tweaks/PowerTileService;Z)V
    .locals 0

    invoke-direct {p0}, Ljava/lang/Object;-><init>()V

    iput-object p1, p0, Llocal/m308/tweaks/PowerTileService$Task;->svc:Llocal/m308/tweaks/PowerTileService;

    iput-boolean p2, p0, Llocal/m308/tweaks/PowerTileService$Task;->click:Z

    return-void
.end method

.method public run()V
    .locals 2

    iget-object v0, p0, Llocal/m308/tweaks/PowerTileService$Task;->svc:Llocal/m308/tweaks/PowerTileService;

    iget-boolean v1, p0, Llocal/m308/tweaks/PowerTileService$Task;->click:Z

    invoke-virtual {v0, v1}, Llocal/m308/tweaks/PowerTileService;->work(Z)V

    return-void
.end method
