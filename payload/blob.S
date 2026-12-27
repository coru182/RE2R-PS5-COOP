    .section .rodata
    .globl core_so, core_so_end, script, script_end, script0, script0_end, script1, script1_end
    .balign 16
core_so: .incbin "build/ingame.so"
core_so_end:
script: .incbin "ingame/monitor.lua"
script_end:
script0: .incbin "ingame/compat.lua"
script0_end:
script1: .incbin "ingame/draw.lua"
script1_end:
    .section .note.GNU-stack,"",@progbits
