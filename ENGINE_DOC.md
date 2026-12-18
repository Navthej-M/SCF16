# SCF16 Engine Functions Documentation

This is directly extracted from `SCF16/SCF16_Macros.inc` and `SCF16/SCF16.asm`.

---

## Macros

`SCF_SCREEN_WIDTH` and `SCF_SCREEN_HEIGHT` stores the screen width and height (`320x200`)

`SCF_MAX_PIXELS` contains `(SCREEN_WIDTH * SCREEN_HEIGHT)`


## Structs

### `SCF_Rect`

| Field | Type | Size | Description |
| :--- | :--- | :--- | :--- |
| `.x` | `word` | 2B | X position |
| `.y` | `word` | 2B | Y position |
| `.w` | `word` | 2B | Width |
| `.h` | `word` | 2B | Height |

---

### `SCF_Animation`

| Field | Type | Size | Description |
| :--- | :--- | :--- | :--- |
| `.change_frame` | `word` | 2B | Advance to next sprite every `.change_frame` frames. |
| `.total_frames` | `word` | 2B | Total frames in the animation. |
| `.frames_org` | `word` | 2B | Starting address of the head of frames. |
| `.playing` | `word` | 2B | Playback state (`true` = play, `false` = pause). |

> ** NOTE: **
> * **Struct Padding:** Struct instantiation must end with to initialize the private members:
>   ```nasm
>   times (SCF_Animation_size - (\$ - FRAMES_LABEL)) db 0
>   ```

---

## Functions

### SCF_Init

SHOULD CALL FIRST BEFORE MAINLOOP

This function is the very important funtion to call. This initilizes the
core requirements for this engine to work

---

### SCF_GetPixelIndex

This function will se DI to index calculated from X and Y.
In specific ERROR cases where index is about to cross the screen, it sets DI
to ERROR_IN_PIXEL_INDEX. For specific cases, I also made diffrent child
macros for this error:
   `PIXEL_INDEX_ERROR_X_LESSER_THAN_0`,
   `PIXEL_INDEX_ERROR_X_GREATER_OR_EQUALS_DISPLAY_X`,
   `PIXEL_INDEX_ERROR_Y_LESSER_THAN_0`,
   `PIXEL_INDEX_ERROR_Y_GREATER_OR_EQUALS_DISPLAY_Y`
If error happens, CX will store it. So, CX also should be reserved for this
function.
Thier name signifies their meaning.

So, always SHOULD check the value of DI after calling this function. Like,
ALWAYS.

#### ARGS

  **AX**: X position

  **BX**: Y position

  **CX**: Reserved for error type

---

###  SCF_WaitVsync

This will wait for the CPU until next refresh cycle begins. During rendering,
usage of this will make rendering smoother since all starts at a fresh start.

---

### SCF_Sleep

This function will make the CPU sleep for ax in MICRO SECONDS.

### ARGS

   **AX**: High 16 bits of delay (microsecond)

   **BX**: Low 16 bits of delay (microsecond)

---

### SCF_Render

This function will render the screen. Should use this at the end of the
mainloop. For much smoothness, this engine uses double-buffered rendering.
Rendering will wait fot VSYNCat the very start. So, not critical to do it
before rendering

---

### SCF_ClearScreen

This function will clear the screen using the global color. In short, this
will convert EVERY pixel into that color. So, this should be used at the
start of the mainloop.
Running this at the VERY START of the mainloop is required.

---

### SCF_SetColor

This function will set the GLOBAL_COLOR to `color`. Should use this always
before drawing anything cuz, in most cases, if it's missed, don't wonder why
the shape is missing.
All shapes and EVERYTHING uses this same flag for color. So, this should get
frequently get updated

#### ARGS

  **AL**: color

---

### SCF_KeyPress

This set AX to 0 if no key is pressed and put ASCII of the pressed key into
AL and put the scancode in AH, if pressed.
So, should always check if AX is 0.

#### ARGS

  **AX**: KEY_BUFFER

---

### SCF_SetFrameCountResetLimit

This will update the `FRAME_COUNT_RESET_LIMIT` flag to `i`.
`FRAME_COUNT_RESET_LIMIT` is a flag which helps to calculate frame count with
a limit, like, each iteration, frame count increases, but if it reachs to
this flag, it resets to 0.
This can be VERY usefull for animations.

#### ARGS

  **AX**: i

---

### SCF_GetFrameCount

This will set AX the frame count. The frame-count will get increased all time
after rendering, and will reset to 0 after getting greater than
`FRAME_COUNT_RESET`.
This have NOTHING to do with FPS.

---

### SCF_DrawPoint

This will draw a point on {`X`, `Y`} with the global color.

#### ARGS

  **AX**: X

  **BX**: Y

---

### SCF_DrawRect

This function will draw a rectangle based on `rect` and the global color.
Just a rectangle, not filled, just the outline.

#### ARGS

  **AX**: SCF_Rect (a pointer to a label which is the struct SCF_Rect)

Example:

``` asm
rect:
   istruc SCF_Rect
       at SCF_Rect.x, dw 0
       at SCF_Rect.y, dw 0
       at SCF_Rect.w, dw 16
       at SCF_Rect.h, dw 16
   iend
```

Then set color, move `rect` to ax, call.

---

### SCF_DrawFilledRect

This function will draw a rectangle and behaives like the prv `draw_rect`.
The only diffrence is that this is a filled rectangle, not only the outlines
are in the color, but the whole body.

#### ARGS

  **AX**: rect

---


### SCF_DrawImg

This function will draw an image on the screen. But, this one is VERY basic
--- no resize, size for the image rect should be EXACTLY the image size, and
no image more than 320x200.  The image just acts like other all rectangle,
but there is a texture, that's it.

As I said, the image resolution and the width and height for the rect should
EXACTLY be the same cuz this is just VERY VERY simple.
The image should be loaded inside a label, this won't even read the image but
the bytes from the label.

#### ARGS

  **ax**: Rect

  **bx**: Address of the label containg ONLY image datail (bytes)

---

### SCF_DrawAnimatedImg

This is just an abstraction over normal image drawer. This will make playing
animation simpler.

Animation struc explains ALLL about it's arg and how it works. Since each
animation have it's own seperate struc, it's easy to manage multiple
animations!
In the struc, there are also PRIVATE things. It's value is managed by this
function and SHOULD initilize it to 0 and SHOULD NEVER touch it later. If
either of these goes wrong, the animation will be corrupted.

Example on Animation struc:

 ``` asm
bird_animation:
      istruc SCF_Animation
          at SCF_Animation.change_frame, dw 1
          at SCF_Animation.total_frames, dw FRAME_COUNT
          at SCF_Animation.frames_org,   dw FRAMES_LABEL
          at SCF_Animation.playing,      db 1
      iend

      ; filling private with 0
      times (SCF_Animation_size - ($ - FRAMES_LABEL)) db 0
 ```

#### ARGS:

  **AX**: SCF_Rect (NOTE, w and h should be same across all)

  **BX**: SCF_Animation struct

---

### SCF_DrawStr

This function will draw a null terminated string with color flag
which is changable by `SCF_SetColor`
Have no font? No problem, if the font arg is 0, it'll use a default 16x16
font.

For font, there IS a struc called `SCF_Font` (defined in `SCF16_Macros.inc`).
Lemme breafly drive through it with a sample code peace which this function
actually used for making default font.

``` asm
  .default_font:
      istruc SCF_Font
          at SCF_Font.w, dw 16 ; width
          at SCF_Font.h, dw 16 ; height
          at SCF_Font.font_table, dw _default_font_table ; font table
      iend
```
Talking about the font table, the table should contain address for all font
glyphs from ASCII 0.
Example

``` asm
font_table:
      dw address_ASCII_0
      dw address_ASCII_1
      ; ... should go on like that
```

The default font do HAVE a table with 128 entries, but, not all of them do
work. For the ones with no glymp, it is pointing to a fallback glymp called
`_default_16x16_unknown`

#### ARGS

**AX**: X position of the string

**BX**: Y position of the string

**CX**: String pointer (string should be null terminated)

**DX**: `SCF_Font` with all filled for custom font and size, 0 for default font

---

### SCF_Random

This function will generate a random number from 1 to n (n < 65535)

#### ARGS:

**AX**: n

#### Return:

**AX**: The generated random number in range 0..n

---

### SCF_DelayForFPS

This function is an abstraction over `SCF_Sleep`. This will delay the
mainloop according to the `FPS`.

#### ARGS

**AX**: FPS (>=16)

---

### SCF_CheckRectCollision

Will return true if two rects from the input are colliding each other

#### Args:

 **AX**: Rect A

 **BX**: Rect B

#### Return:

 **AX**: 1 if true and 0 if not
