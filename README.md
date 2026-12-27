# SCF16 (**S**uper**C**ali**F**ragilisticexpialidocious16)

`SCF16` is SINGLE FILE (DOUBLE FILE, while counting `SCF16/SCF16_Macros.inc`) bare
metal 2D game engine which will work on 16 BIT Real Mode in x86 CPU.
This also can render text, image, and have a built-in animation player, by far.

All the functions are documented inside the `SCF16/SCF16.asm` itself.
So, to know about applying the engine, refer the source code.
> [!NOTE]
> So far, this only supports 8bit colors and a tiny `320x200` resolution.
> So far, this only supports INTEL SYNTAX (`nasm`). So, the game should also
  follow that.

---

## Core Requirements

- 98 sectors will be a nice choice and increase accordingly. This contains a
  basic font built inside.
- By this current version, I hard-coded the `backbuffer` to be at `0x2000`, so,
  stack, by default, is expected to be from `0x0000` to `0x7c00`. So, if the
  stack is at a different place, should change the macro `BACKBUFFER`
- `DS` should be initialized to 0 because, apparently, CPU use this to
  read/write local and global variables

---

## Setup and Usage

1. Grab the `SCF16/SCF16.asm` and `SCF16/SCF16_Macros.inc` from this repo to the project.
2. Now, to the main file, at the VERY START, add
   `%include "path/of/SCF16/SCF16_Macros.inc"` and `%include "path/of/SCF16/SCF16.asm` at
   VERY END
3. Go to the file to know about the usage of engine since all functions are
   documented before declaration. (or check `ENGINE_DOC.md` to see ONLY
   EXPLANATION of functions and objects, no source code in middle).

A small example is given below:

``` asm

; including the macros at very start
%include "third_party/SCF16/SCF16/SCF16_Macros.inc"

; main function before main loop
main:
    ; initializing the engine (VERY IMPORTANT)
    call        SCF_Init

; main loop
.mainloop:
    .INPUTS:
    ; managing all inputs...

    .UPDATE:
    ; updating states...

    .DRAW:
    ; drawing objects...

    ; clearing background with white color
    mov         al, SCF_COLOR_WHITE
    call        SCF_SetColor
    call        SCF_ClearScreen

    ; setting color to red
    mov         al, SCF_COLOR_RED
    call        SCF_SetColor

    ; drawing the rectangle
    mov         ax, rect
    call        SCF_DrawFilledRect

    .RENDER:
    ; rendering and looping
    call        SCF_Render
    jmp         .mainloop

; A 32x32 rectangle at center (x: 144, y: 84, w: 32, h: 32)
rect:
    istruc SCF_Rect
        at SCF_Rect.x, dw 144
        at SCF_Rect.y, dw 84
        at SCF_Rect.w, dw 32
        at SCF_Rect.h, dw 32
    iend

; including the actual engine at very end
%include "third_party/SCF16/SCF16/SCF16.asm"
```

This will draw a RED Rectangle at the center with a size of `32x32`, on
background color white.
