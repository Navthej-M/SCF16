; MIT License
;
; Copyright (c) 2026 Navthej
;
; Permission is hereby granted, free of charge, to any person obtaining a copy
; of this software and associated documentation files (the "Software"), to deal
; in the Software without restriction, including without limitation the rights
; to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
; copies of the Software, and to permit persons to whom the Software is
; furnished to do so, subject to the following conditions:
;
; The above copyright notice and this permission notice shall be included in all
; copies or substantial portions of the Software.
;
; THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
; IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
; FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
; AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
; LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
; OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
; SOFTWARE.

; SCF_Init
;
; SHOULD CALL FIRST BEFORE MAINLOOP
;
; This function is the very important funtion to call. This initilizes the
; core requirements for this engine to work
SCF_Init:
    pusha

    ; setting video mode to VGA Mode 13h
    mov         ax, 0x0013
    int         0x10

    ; making CS point to BACKBUFFER
    mov         ax, __BACKBUFFER__
    mov         es, ax

    xor         di, di  ; pizel iterator should start from pixel 0 lol

    ; seeding the PRNG
    ;
    xor         ax, ax
    int         0x1A ; ah=0, returs tick count in CX:DX

    test        dx, dx ; seed should NEVER be 0
    jne         .seed_it
    mov         dx, 0xACE1
    .seed_it:
    mov         word [_random_seed], dx

    popa
    ret

; SCF_GetPixelIndex
;
; This function will se DI to index calculated from X and Y.
; In specific ERROR cases where index is about to cross the screen, it sets DI
; to ERROR_IN_PIXEL_INDEX. For specific cases, I also made diffrent child
; macros for this error:
;    PIXEL_INDEX_ERROR_X_LESSER_THAN_0,
;    PIXEL_INDEX_ERROR_X_GREATER_OR_EQUALS_DISPLAY_X,
;    PIXEL_INDEX_ERROR_Y_LESSER_THAN_0,
;    PIXEL_INDEX_ERROR_Y_GREATER_OR_EQUALS_DISPLAY_Y
; If error happens, CX will store it. So, CX also should be reserved for this
; function.
; Thier name signifies their meaning.
;
; So, always SHOULD check the value of DI after calling this function. Like,
; ALWAYS.
;
; ARGS:
;   ax: X position
;   bx: Y position
;   cx: Reserved for error type
SCF_GetPixelIndex:
    ; OUT_OF_SCREEN cases
    cmp         ax, 0 ; x < 0
    jl          .x_less_than_zero
    cmp         ax, SCF_SCREEN_WIDTH ; x >= SCREEN_WIDTH
    jge         .x_greater_or_equals_display_x
    cmp         bx, 0 ; y < 0
    jl          .y_lesser_than_0
    cmp         bx, SCF_SCREEN_HEIGHT ; y >= SCREEN_HEIGHT
    jge         .y_greater_or_equals_display_y

    ; to avoid mul if y is 0
    test        bx, bx
    jz          .y_is_zero

    ; using that formula to geet 1D index from a 2D vector
    push        ax
    imul        di, bx, SCF_SCREEN_WIDTH   ; di = Y * SCF_SCREEN_WIDTH
    add         di, ax                 ; di = (Y * SCF_SCREEN_WIDTH) + X
    pop         ax
    ret

    .x_less_than_zero:
        mov         di, ERROR_IN_PIXEL_INDEX
        mov         cx, PIXEL_INDEX_ERROR_X_LESSER_THAN_0
        ret

    .x_greater_or_equals_display_x:
        mov         di, ERROR_IN_PIXEL_INDEX
        mov         cx, PIXEL_INDEX_ERROR_X_GREATER_OR_EQUALS_DISPLAY_X
        ret

    .y_lesser_than_0:
        mov         di, ERROR_IN_PIXEL_INDEX
        mov         cx, PIXEL_INDEX_ERROR_Y_LESSER_THAN_0
        ret

    .y_greater_or_equals_display_y:
        mov         di, ERROR_IN_PIXEL_INDEX
        mov         cx, PIXEL_INDEX_ERROR_Y_GREATER_OR_EQUALS_DISPLAY_Y
        ret

    .y_is_zero:
        mov         di, ax
        ret

; SCF_WaitVsync
;
; This will wait for the CPU until next refresh cycle begins. During rendering,
; usage of this will make rendering smoother since all starts at a fresh start.
SCF_WaitVsync:
    push        ax
    push        dx
    mov         dx, 0x03DA ; pointing dx to the VGA input status reg 1

    ; waiting for the currunt vsync to reach end (by checking if bit 3 == 0)
    .wait_end:
        in          al, dx
        test        al, 0x08 ; checkig bit 3 (0b00001000) (al & 0x08)
        jnz         .wait_end ; if bit 3 is 0 (still drawing), checking AGAIN

    .wait_start:
        in          al, dx
        test        al, 0x08
        jz          .wait_start ; waiting until next retrace begins

        pop         dx
        pop         ax
        ret

; SCF_Sleep
;
; This function will make the CPU sleep for ax in MICRO SECONDS.
;
; ARGS:
;    ax: High 16 bits of delay (microsecond)
;    bx: Low 16 bits of delay (microsecond)
SCF_Sleep:
    pusha

    ; ax:bx = cx:bx for int 0x15,ah=0x06
    mov         cx, ax ; high 16 bit
    mov         dx, bx ; low 16 bit
    mov         ah, 0x86
    int         0x15
    jnc         .done ; cf=0???, success
    call        SCF_WaitVsync

.done:
    popa
    ret

; SCF_Render
;
; This function will render the screen. Should use this at the end of the
; mainloop. For much smoothness, this engine uses double-buffered rendering.
; Rendering will wait fot VSYNCat the very start. So, not critical to do it
; before rendering
SCF_Render:
    ; first, wanna wait for VSYNC to make shits smooth
    call        SCF_WaitVsync

    ; I'm gonna use rep movsw here
    pusha
    push        ds

    ; source is to be ds:si.
    mov         ax, __BACKBUFFER__
    mov         ds, ax
    xor         si, si

    ; dest is to be es:di (di is alised as di btw)
    mov         ax, __FRAMEBUFFER__
    mov         es, ax
    xor         di, di

    ; the number of bytes is to be in cx
    mov         cx, SCF_MAX_PIXELS/2  ; movsw is using, so, it needa get divided
                                  ; by 2 cuz, it's Word, aint Byte and pizels
                                  ; are in Bytes here

    cld ; clearing destination flag to say to move FORWARD, not Backword
    rep movsw ; the king!!

    pop         ds ; since rep movsw is now success, giving ds back it's value

    ; pointing back to the backbuffer
    mov         ax, __BACKBUFFER__
    mov         es, ax

    ; setting frame count to 0 if greater than the limit, else increasing
    mov         ax, [_frame_count]
    cmp         ax, [_frame_count_reset_limit]
    jg          .reset_fc
    jmp         .inc_fc

    .reset_fc:
        mov         word [_frame_count], 0
        jmp         .done

    .inc_fc:
        inc         word [_frame_count]

    .done:

    popa

    ret

; SCF_ClearScreen
;
; This function will clear the screen using the global color. In short, this
; will convert EVERY pixel into that color. So, this should be used at the
; start of the mainloop.
; Running this at the VERY START of the mainloop is required.
SCF_ClearScreen:
    ; I'm gonna use rep stosw here

    pusha

    ; source is to be ax (color)
    mov         al, [_draw_color]
    mov         ah, al

    ; destination is to be es:di
    ; but, es should be pointing to the backbuffer cuz, nobody
    ; gonna call ts from outside mainloop

    ; count is to be in CX
    xor         di, di ; di 0 to start at the very begening
    mov         cx, SCF_MAX_PIXELS/2

    cld
    rep stosw

    popa
    ret

; SCF_SetColor
;
; This function will set the GLOBAL_COLOR to `color`. Should use this always
; before drawing anything cuz, in most cases, if it's missed, don't wonder why
; the shape is missing.
; All shapes and EVERYTHING uses this same flag for color. So, this should get
; frequently get updated
;
; ARGS:
;   al: color
SCF_SetColor:
    mov         [_draw_color], al
    ret

; SCF_KeyPress
;
; This set AX to 0 if no key is pressed and put ASCII of the pressed key into
; AL and put the scancode in AH, if pressed.
; So, should always check if AX is 0.
;
; ARGS:
;   ax: KEY_BUFFER
SCF_KeyPress:
    push        bx ; gonna use bx to store the last pressed key to clear the
                   ; buffer every time since bios push ~30 times a second to
                   ; the pressed key and creates a mess of trafic

    xor         bx, bx ; bx is gonna hold the latest pressed key

    .loop:
        mov         ah, 0x01 ; intrrupt function: check keyboard buffer
        int         0x16     ; will set zf=0 if key pressed
        jz          .done    ; now, buffer is empty, and bx used to store last
                             ; key, so, now it's ready to return! If no key
                             ; pressed, still, bx was 0, so will make ax=bx and
                             ; return!

        ; now it's sure that a key is pressed and now function 0 in intrupt
        ; 0x16 will set ah=scancode and al=ASCII
        xor         ax, ax
        int         0x16
        mov         bx, ax ; bx=new key
        jmp         .loop ; so, jumping until buffer is empty

    .done:
        mov         ax, bx
        pop         bx
        ret

; SCF_SetFrameCountResetLimit
;
; This will update the `FRAME_COUNT_RESET_LIMIT` flag to `i`.
; `FRAME_COUNT_RESET_LIMIT` is a flag which helps to calculate frame count with
; a limit, like, each iteration, frame count increases, but if it reachs to
; this flag, it resets to 0.
; This can be VERY usefull for animations.
;
; ARGS:
;   ax: i
SCF_SetFrameCountResetLimit:
    ; setting _frame_count_reset_limit to ax
    mov         word [_frame_count_reset_limit], ax
    ret

; SCF_GetFrameCount
;
; This will set AX the frame count. The frame-count will get increased all time
; after rendering, and will reset to 0 after getting greater than
; `FRAME_COUNT_RESET`.
; This have NOTHING to do with FPS.
SCF_GetFrameCount:
    ; returing (setting ax to) _frame_count
    mov         ax, [_frame_count]
    ret

; SCF_DrawPoint
;
; This will draw a point on {`X`, `Y`} with the global color.
;
; ARGS:
;   ax: X
;   bx: Y
SCF_DrawPoint:
    pusha

    call        SCF_GetPixelIndex ; now, di is updated to the new index
    cmp         di, ERROR_IN_PIXEL_INDEX
    je          .done

    mov         al, [_draw_color]
    mov         byte [es:di], al

    .done:

    popa
    ret

; SCF_DrawRect
;
; This function will draw a rectangle based on `rect` and the global color.
; Just a rectangle, not filled, just the outline.
;
; ARGS:
;   ax: rect (a pointer to a label which is the struct Rect)
;
; Example:
;
; ``` asm
; rect:
;    istruc SCF_Rect
;        at SCF_SCF_Rect.x, dw 0
;        at SCF_SCF_Rect.y, dw 0
;        at SCF_SCF_Rect.w, dw 16
;        at SCF_SCF_Rect.h, dw 16
;    iend
; ```
;
; Then set color, move `rect` to ax, call.
SCF_DrawRect:
    pusha

    ; resetting flags
    mov         byte [.draw_left], 1
    mov         byte [.draw_top], 1

    ; collecting x,y,w,h
    mov         si, ax
    mov         ax, [si + SCF_Rect.x]
    mov         bx, [si + SCF_Rect.y]
    mov         cx, [si + SCF_Rect.w]
    mov         dx, [si + SCF_Rect.h]

    ; exitting if w or hight is <=0
    cmp         cx, 0
    jle         .done
    cmp         dx, 0
    jle         .done

    ; exitting if w or height is >= screen limit
    cmp         cx, SCF_SCREEN_WIDTH
    ja          .done
    cmp         dx, SCF_SCREEN_HEIGHT
    ja          .done

    ; assigning local variables
    mov         word [.x], ax
    mov         word [.y], bx
    mov         word [.w], cx
    mov         word [.h], dx

    ; first, I'ma check if anything is crossing bonds of screen (half/full)
    ; then audjust settings, then draw normally

    ; checking if x is completely off screen
    cmp         ax, SCF_SCREEN_WIDTH
    jge         .done

    add         ax, cx
    cmp         ax, 0
    jl          .done
    mov         ax, [.x] ; restoring

    ; checking x < 0 and making sure that only to skip if x + w < 0
    cmp         ax, 0
    jl          .check_width
    jmp         .check_width_end

    .check_width:
        add         ax, [.w] ; x += w
        cmp         ax, 0
        jae         .x_width_still_there
        jmp         .check_width_end

        ; I'm gonna reduce width (w = w - x) and set x = 0, then hide left
        .x_width_still_there:
            mov         cx, [.w]
            add         cx, [.x] ; w += x (since x is negative, w will shrink)
            mov         word [.w], cx
            xor         ax, ax ; x = 0
            mov         word [.x], ax

            mov         byte [.draw_left], 0 ; draw_rect = false

    .check_width_end:

    ; checkig if x+w is crossing screen x, audjust width if true to prevent
    ; wrapping to the other side
    mov         ax, [.x]
    add         ax, [.w] ; x+=w
    cmp         ax, SCF_SCREEN_WIDTH
    jae         .no_x_wrap
    jmp         .no_x_wrap_end

    ; I'ma make w = SCF_SCREEN_WIDTH - x, and dont wanna hide right side since
    ; 'SCF_GetPixelIndex' will ofc send it's off screen and will get hiden
    ; automaticlally
    .no_x_wrap:
        mov         cx, SCF_SCREEN_WIDTH ; w = SCREEN_WIDTH
        sub         cx, [.x]         ; w -= x
        mov         word [.w], cx

    .no_x_wrap_end:

    ; same doing to not to hide the entire rect if touched at the top (btm is
    ; fine, thanks to the "smart" SCF_GetPixelIndex, but for top, I needa make
    ; y+=w if y+h<0.)
    mov         bx, [.y]
    cmp         bx, 0
    jl          .no_y_top_tweak
    jmp         .no_y_top_tweak_end

    .no_y_top_tweak:
        ; now normal y is off screen. now wanna check if y+h is also lesser
        ; than 0... and if so, hide, ELSE, audjust h+=y (which will ofc, shrink
        ; h since y is ofc, negative; then setb y = 0). then hiding the top
        ; line

        ; stop drawing if y+y<0
        add         bx, [.h]
        cmp         bx, 0
        jl          .done

        ; audjusting h+=y, y=0
        mov         cx, [.h]
        add         cx, [.y]
        mov         word [.h], cx
        mov         word [.y], 0

        ; draw_top = false
        mov         byte [.draw_top], 0

    .no_y_top_tweak_end:

    ; again making sure w or h is fine
    cmp         word [.w], 0
    jle         .done
    cmp         word [.h], 0
    jle         .done

    ; putting all local variables into their appropriate registers
    mov         ax, [.x]
    mov         bx, [.y]
    mov         cx, [.w]
    mov         dx, [.h]


    .draw:
        ; top with caring draw_top

        cmp         byte [.draw_top], 0
        je          .top_end

        call        SCF_GetPixelIndex ; di
        cmp         di, ERROR_IN_PIXEL_INDEX
        je          .top_end

        mov         al, [_draw_color] ; al
        rep stosb ; cx already have w

        .top_end:

        ; btm
        mov         cx, [.w]
        mov         ax, [.x]
        add         bx, [.h] ; y += h
        call        SCF_GetPixelIndex ; di=new index

        cmp         di, ERROR_IN_PIXEL_INDEX
        je          .btm_end

        mov         al, [_draw_color]
        rep         stosb

        .btm_end:

        ; left
        cmp         [.draw_left], 0
        je          .left_end

        mov         cx, [.h] ; loop for height times
        mov         ax, [.x]
        mov         bx, [.y]
        .left:
            call        SCF_GetPixelIndex  ; di = start idnex
            cmp         di, ERROR_IN_PIXEL_INDEX
            je          .left_end

            ; drawing the point
            mov         dl, [_draw_color]
            mov         byte [es:di], dl

            inc         bx ; next row
            loop        .left

        .left_end:

        ; right
        mov         cx, [.h]
        inc         cx ; loop for (h+1) times
        mov         ax, [.x]
        mov         bx, [.y]
        add         ax, [.w] ; to reach at the end
        .right:
            call        SCF_GetPixelIndex  ; di = start index
            cmp         di, ERROR_IN_PIXEL_INDEX
            je          .right_end

            ; drawing the point
            mov         dl, [_draw_color]
            mov         byte [es:di], dl

            inc         bx ; next row
            loop        .right

        .right_end:

    .done:
        popa
        ret

    ; local variables
    .x: dw 0
    .y: dw 0
    .w: dw 0
    .h: dw 0
    .draw_left: db 1 ; true
    .draw_top: db 1  ; true

; SCF_DrawFilledRect
;
; This function will draw a rectangle and behaives like the prv `draw_rect`.
; The only diffrence is that this is a filled rectangle, not only the outlines
; are in the color, but the whole body.
;
; ARGS:
;   ax: rect
SCF_DrawFilledRect:
    pusha

    ; collecting x,y,w,h
    mov         si, ax
    mov         ax, [si + SCF_Rect.x]
    mov         bx, [si + SCF_Rect.y]
    mov         cx, [si + SCF_Rect.w]
    mov         dx, [si + SCF_Rect.h]

    ; exitting if w or hight is <=0
    cmp         cx, 0
    jle         .done
    cmp         dx, 0
    jle         .done

    ; before all, wanna make sure all are fine

    ; skipping if rect is outta screen
    cmp         ax, SCF_SCREEN_WIDTH
    jge         .done
    cmp         bx, SCF_SCREEN_HEIGHT
    jge         .done

    ; making rect not to hide when x<0 and making it only if x+w<0
    cmp         ax, 0
    jle         .justice_for_x
    jmp         .justice_for_x_end

    ; will check if x+w<0, if so, then skipping, else, shrinking width and
    ; making x=0
    .justice_for_x:
        mov         bp, ax
        add         bp, cx ; bp=x+w

        ; skipping if x+w<0
        cmp         bp, 0
        jl          .done

        ; shrinking w and making x=0
        add         cx, ax ; since ax is negative, sure width will shrink
        xor         ax, ax ; x=0

    .justice_for_x_end:

    ; now to not to make x wrap when x+w>SCREEN_WIDTH, checking if
    ; x+w>SCREEN_WIDTH, if so, w=SCREEN_WIDTH-x
    mov         bp, ax
    add         bp, cx ; bp=x+w

    cmp         bp, SCF_SCREEN_WIDTH
    jae         .no_wrap_x
    jmp         .no_wrap_x_end

    .no_wrap_x:
        mov         bp, ax
        mov         cx, SCF_SCREEN_WIDTH
        sub         cx, bp ; w=SCREEN_WIDTH-x

    .no_wrap_x_end:

    ; Y wrap
    cmp         bx, 0
    jge         .y_top_ok
    add         dx, bx
    xor         bx, bx
    test        dx, dx
    jle         .done
    .y_top_ok:
        mov         bp, bx
        add         bp, dx
        cmp         bp, SCF_SCREEN_HEIGHT
        jle         .y_bot_ok
        mov         dx, SCF_SCREEN_HEIGHT
        sub         dx, bx
        test        dx, dx
        jle         .done
    .y_bot_ok:

    ; double checking if w and h are fine
    cmp         cx, 0
    jle         .done
    cmp         dx, 0
    jle         .done

    mov         bp, ax ; saving x in bp -- for rep stosb, ax will change
    mov         si, cx ; saving width in si -- cx will get changed by rep stosb
    mov         cx, dx ; cx = height (number of times .loop to iterate)
    .loop:
        push        cx ; pushing for the 'loop' instruct

        mov         ax, bp ; setting up ax for x pos (y is untouched btw)
        call        SCF_GetPixelIndex  ; for rep stosb, DI DONE!

        cmp         di, ERROR_IN_PIXEL_INDEX
        jne          .out_of_screen_case_end

        .out_of_screen_case:
            pop         cx
            inc         bx ; next row
            dec         cx
            jmp        .loop

        .out_of_screen_case_end:

        mov         al, [_draw_color] ; AL DONE!
        mov         cx, si            ; CX DONE!

        cld
        rep stosb ; Now, from DI, AL repated for CX times!

        pop         cx
        inc         bx
        loop        .loop

    .done:

    popa
    ret

; SCF_DrawImg
;
; This function will draw an image on the screen. But, this one is VERY basic
; --- no resize, size for the image rect should be EXACTLY the image size, and
; no image more than 320x200.  The image just acts like other all rectangle,
; but there is a texture, that's it.
;
; As I said, the image resolution and the width and height for the rect should
; EXACTLY be the same cuz this is just VERY VERY simple.
; The image should be loaded inside a label, this won't even read the image but
; the bytes from the label.
;
; ARGS:
;   ax: Rect
;   bx: Address of the label containg ONLY image datail (bytes)
SCF_DrawImg:
    pusha

    ; collecting x,y,w,h and storing image in SI
    mov         bp, bx
    mov         si, ax
    mov         ax, [si + SCF_Rect.x]
    mov         bx, [si + SCF_Rect.y]
    mov         cx, [si + SCF_Rect.w]
    mov         dx, [si + SCF_Rect.h]
    mov         si, bp

    ; giving variables the appropriate values
    mov         word [.x], ax
    mov         word [.w], cx
    mov         word [.h], dx
    mov         word [.orig_w], cx
    mov         word [.skip], 0

    ; exiting if w or height is <= 0
    cmp         cx, 0
    jle         .done
    cmp         dx, 0
    jle         .done

    ; exiting if w or height is > screen limit
    cmp         cx, SCF_SCREEN_WIDTH
    ja          .done
    cmp         dx, SCF_SCREEN_HEIGHT
    ja          .done

    ; skipping if rect is outta screen
    cmp         ax, SCF_SCREEN_WIDTH
    jge         .done
    cmp         bx, SCF_SCREEN_HEIGHT
    jge         .done

    ; Checking left edge clipping (x < 0)
    cmp         ax, 0
    jl          .justice_for_x
    jmp         .justice_for_x_end

    .justice_for_x:
        mov         bp, ax
        add         bp, cx ; bp = x + w
        cmp         bp, 0
        jle         .done

        ; shrinking width and advancing img ptr and setting x=0
        add         cx, ax  ; shrinking width (x is neg ofc)
        mov         word [.w], cx
        sub         si, ax  ; advancing img ptr by -x
        xor         ax, ax  ; x = 0
        mov         word [.x], ax

    .justice_for_x_end:

    ; Right edge clipping (x+w > SCREEN_WIDTH)
    mov         bp, ax
    add         bp, cx
    cmp         bp, SCF_SCREEN_WIDTH
    jle         .no_wrap_x_end

    mov         cx, SCF_SCREEN_WIDTH
    sub         cx, ax   ; w = SCREEN_WIDTH - x
    mov         word [.w], cx

    .no_wrap_x_end:

    ; calculating how many bytes to skip in SI at the end of each row
    ; n (.skip) = original width - currunt width
    mov         bp, [.orig_w]
    sub         bp, [.w]
    mov         word [.skip], bp

    ; double checking if w and h are fine
    cmp         word [.w], 0
    jle         .done
    cmp         word [.h], 0
    jle         .done

    .draw:
        mov         cx, dx ; to repeat height times
        .row:
            push        cx ; saving row loop counter since .col also need cx

            call        SCF_GetPixelIndex
            cmp         di, ERROR_IN_PIXEL_INDEX
            je          .out_of_screen_case

            mov         cx, [.w] ; to loop width times
            .col:
                mov         bp, ax
                mov         al, [si]

                cmp         al, 0x00
                je          .draw_end

                cmp         byte [_draw_img_change_FF_to_color], 0
                je          .chnage_FF_to__draw_color_end
                jmp         .chnage_FF_to__draw_color

                .chnage_FF_to__draw_color:
                    cmp         al, 0xFF
                    jne         .chnage_FF_to__draw_color_end

                    mov         al, [_draw_color]
                .chnage_FF_to__draw_color_end:
                    mov         byte [_draw_img_change_FF_to_color], 1

                mov         byte [es:di], al

                .draw_end:
                mov         ax, bp
                inc         di
                inc         si
                loop        .col

            add         si, [.skip] ; aligning SI to next row
            inc         bx
            pop         cx
            loop        .row
            jmp         .done

        .out_of_screen_case:
            add         si, [.orig_w] ; skipping full off-screen row
            inc         bx
            pop         cx  ; keeping stack balanced
            loop        .row

    .done:
    popa
    ret

    ; local variables
    .x:      dw 0
    .w:      dw 0
    .h:      dw 0
    .orig_w: dw 0
    .skip:   dw 0


; SCF_DrawAnimatedImg
;
; This is just an abstraction over normal image drawer. This will make playing
; animation simpler.
;
; Animation struc explains ALLL about it's arg and how it works. Since each
; animation have it's own seperate struc, it's easy to manage multiple
; animations!
; In the struc, there are also PRIVATE things. It's value is managed by this
; function and SHOULD initilize it to 0 and SHOULD NEVER touch it later. If
; either of these goes wrong, the animation will be corrupted.
;
; Example on Animation struc:
;
;  ``` asm
; bird_animation:
;       istruc SCF_Animation
;           at SCF_Animation.change_frame, dw 1
;           at SCF_Animation.total_frames, dw FRAME_COUNT
;           at SCF_Animation.frames_org,   dw FRAMES_LABEL
;           at SCF_Animation.playing,      db 1
;       iend
;
;       ; filling private with 0
;       times (SCF_Animation_size - ($ - FRAMES_LABEL)) db 0
;  ```
;
; ARGS:
;   ax: SCF_Rect (NOTE, w and h should be same across all)
;   bx: SCF_Animation struct
SCF_DrawAnimatedImg:
    pusha

    mov         di, bx

    ; Exitting if playing flag is falle
    cmp         byte [di + SCF_Animation.playing], 0
    je          .done

    mov         dx, [di + SCF_Animation.change_frame] ; DX = change_frame
    mov         si, [di + SCF_Animation.frames_org] ; SI points to the org frame

    ; SI = _last_frame_index * 2 to not to stay with first frame all time
    add         si, [di + SCF_Animation._last_frame_index]
    add         si, [di + SCF_Animation._last_frame_index]

    ; now wanna draw the image, SI will increase by 2 every iteration
    mov         bx, [si]
    call        SCF_DrawImg ; since AX=Rect, BX=Label(SI)

    ; advancing frame according to the frame count
    cmp         word [di + SCF_Animation._currunt_frame], dx
    jne         .done
    mov         word [di + SCF_Animation._currunt_frame], 0 ; resetting frame

    ; going back to index 0 if currunt frame is last frame
    mov         ax, [di + SCF_Animation._last_frame_index]
    inc         ax
    cmp         ax, [di + SCF_Animation.total_frames]
    jb          .save_index
    xor         ax, ax

    .save_index:
        mov         word [di + SCF_Animation._last_frame_index], ax

    .done:

    inc         word [di + SCF_Animation._currunt_frame]

    ; dx gonns store frames
    popa
    ret

; SCF_DrawStr
;
; This function will draw a null terminated string with color flag
; which is changable by `SCF_SetColor`
; Have no font? No problem, if the font arg is 0, it'll use a default 16x16
; font.
;
; For font, there IS a struc called `SCF_Font` (defined in `SCF16_Macros.inc`).
; Lemme breafly drive through it with a sample code peace which this function
; actually used for making default font.
;
; ``` asm
;   .default_font:
;       istruc SCF_Font
;           at SCF_Font.w, dw 16 ; width
;           at SCF_Font.h, dw 16 ; height
;           at SCF_Font.font_table, dw _default_font_table ; font table
;       iend
; ```
; Talking about the font table, the table should contain address for all font
; glyphs from ASCII 0.
; Example
;
; ``` asm
; font_table:
;       dw address_ASCII_0
;       dw address_ASCII_1
;       ; ... should go on like that
; ```
;
; The default font do HAVE a table with 128 entries, but, not all of them do
; work. For the ones with no glymp, it is pointing to a fallback glymp called
; `_default_16x16_unknown`
;
; ARGS:
;  ax: X position of the string
;  bx: Y position of the string
;  cx: String pointer (string should be null terminated)
;  dx: SCF_Font with all filled for custum font and size, 0 for default font
SCF_DrawStr:
    pusha

    ; assigning default font if dx is 0
    cmp         dx, 0
    je          .put_new_font
    jmp         .put_new_font_end

    .put_new_font:
        mov         dx, .default_font
    .put_new_font_end:

    ; assigning font details to the appropriate variables
    mov         si, dx
    mov         bp, [si + SCF_Font.w]
    mov         word [.font_w], bp ; font_w
    mov         bp, [si + SCF_Font.h]
    mov         word [.font_h], bp ; font_h
    mov         bp, [si + SCF_Font.font_table]
    mov         word [.font_table], bp ; font_table

    ; updating Rect with font size
    mov         si, .rect
    mov         bp, [.font_w]
    mov         word [si + SCF_Rect.w], bp ; rect.w=font_w
    mov         bp, [.font_h]
    mov         word [si + SCF_Rect.h], bp ; rect.h=font_h

    mov         dx, ax ; dx=ax=x ; making AX free
    mov         bp, bx ; bp=ax=y ; making BX free
    mov         si, cx ; si holding the string ptr (since cx is unmanagable)

    .loop:
        mov         al, [si] ; al = char

        ; breaking if null terminator
        cmp         al, 0x00
        je          .done

        ; pointing al to the character from font table to print
        xor         ah, ah
        shl         ax, 1 ; ax*2, since word (al was holding char btw)
        mov         di, ax ; now DI holds the address

        ; updating the Rect for using SCF_DrawImg
        mov         word [.rect + SCF_Rect.x], dx ; rect.x=x
        mov         word [.rect + SCF_Rect.y], bp ; rect.y=y

        ; drawing
        mov         ax, .rect ; ax=rect
        mov         bx, [.font_table]
        mov         bx, [bx + di] ; bx=img ptr
        mov         byte [_draw_img_change_FF_to_color], 1 ; now font will
                                                           ; follow _draw_color
        call        SCF_DrawImg

        inc         si
        add         dx, [.font_w] ; x+=font_w for next block
        jmp         .loop

    .done:

    popa
    ret

    ; local variables

    ; the struc for default font
    .default_font:
        istruc SCF_Font
            at SCF_Font.w, dw 16
            at SCF_Font.h, dw 16
            at SCF_Font.font_table, dw _default_font_table
        iend

    ; the rect for the image
    .rect:
        istruc SCF_Rect
            at SCF_Rect.x, dw 0
            at SCF_Rect.y, dw 0
            at SCF_Rect.w, dw 0
            at SCF_Rect.h, dw 0
        iend

    .font_w:     dw 0
    .font_h:     dw 0
    .font_table: dw 0


; SCF_Random
;
; This function will generate a random number from 1 to n (n < 65535)
;
; ARGS:
;   ax: n
;   ax: Reserved (will get updated to the number)
SCF_Random:
    push        dx
    push        bx

    mov         bx, ax ; saving the seed in BX since AX is busy
    mov         ax, [_random_seed] ; ax=seed (put by init)

    ; xorshift16 triplet (7, 9, 8) - full 65535 period
    ; idk how this algorithm works, but what I know is that this math work and
    ; is garuntied by some mathemation... and, ngl, math is reliable, so, lemme
    ; trust ts
    mov        dx, ax
    shl        dx, 7
    xor        ax, dx ; x ^= x << 7

    mov        dx, ax
    shr        dx, 9
    xor        ax, dx ; x ^= x >> 9

    mov        dx, ax
    shl        dx, 8
    xor        ax, dx ; x ^= x << 8

    ; now the algorithm did it's work!

    mov        [_random_seed], ax ; updating the flag

    ; making it in n - 1 range
    xor         dx, dx ; dx=0 for 16 bit division
    div         bx ; dividing DX:AX by BX => AX quotient and DX reminder
    mov         ax, dx ; ax = dx = reminder (random 0..(n-1))
    inc         ax ; now ax is random 0..n

    pop         bx
    pop         dx
    ret

; SCF_DelayForFPS
;
; This function is an abstraction over `SCF_Sleep`. This will delay the 
; mainloop according to the `FPS`.
;
; Args:
;  ax: FPS (>=16)
SCF_DelayForFPS:
    pusha

    mov         cx, ax
    mov         dx, 0x000F ; upper 16 bits of 1000000 (0x000F4240)
    mov         ax, 0x4240 ; lower 16 bits of 1000000
    div         cx  ; ax = (DX:AX)/FPS --- 1000000 / FPS; dx = remainder

    mov         bx, ax ; low 16 bits of delay
    xor         ax, ax  ; high 16 bits delay; AX (0 for FPS >= 16)
    call        SCF_Sleep

    popa
    ret

; SCF_CheckRectCollision
;
; Will return true if two rects from the input are colliding each other
;
; Args:
;  ax: Rect A
;  bx: Rect B
;
; Return:
;  ax: 1 if true and 0 if not
SCF_CheckRectCollision:
    push        si
    push        di

    mov         si, ax ; si = r1
    mov         di, bx ; di = r2

    ; r1.right > r2.left
    mov         ax, [si + SCF_Rect.x]
    add         ax, [si + SCF_Rect.w]
    cmp         ax, [di + SCF_Rect.x]
    jle          .no_collision

    ; r1.left < r2.right
    mov         ax, [di + SCF_Rect.x]
    add         ax, [di + SCF_Rect.w]
    cmp         [si + SCF_Rect.x], ax
    jge          .no_collision

    ; r1.bottom > r2.top
    mov         ax, [si + SCF_Rect.y]
    add         ax, [si + SCF_Rect.h]
    cmp         ax, [di + SCF_Rect.y]
    jle          .no_collision

    ; r1.top < r2.bottom
    mov         ax, [di + SCF_Rect.y]
    add         ax, [di + SCF_Rect.h]
    cmp         [si + SCF_Rect.y], ax
    jge          .no_collision

    ; true
    mov         ax, 1
    jmp         .done

    ; false
    .no_collision:
        xor         ax, ax

    .done:
    pop         di
    pop         si
    ret

; the global variable to store color, all render functions looks color from ts
_draw_color: db SCF_COLOR_BLACK
_random_seed: dw 1

; the frame count flags
_frame_count_reset_limit: dw 60 ; 60 default is a GREAAATTT choice
_frame_count: dw 0

_draw_img_change_FF_to_color: db 0 ; if true, in draw_img, for 0xFF,
                                   ; it'll draw _draw_color. i made ts to make
                                   ; font color audjustable.

; FONT

; default font table
_default_font_table:
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_blank
    dw _default_16x16_exclam
    dw _default_16x16_dquote
    dw _default_16x16_hash
    dw _default_16x16_dollar
    dw _default_16x16_percent
    dw _default_16x16_amp
    dw _default_16x16_squote
    dw _default_16x16_lparen
    dw _default_16x16_rparen
    dw _default_16x16_star
    dw _default_16x16_plus
    dw _default_16x16_comma
    dw _default_16x16_minus
    dw _default_16x16_period
    dw _default_16x16_slash
    dw _default_16x16_0
    dw _default_16x16_1
    dw _default_16x16_2
    dw _default_16x16_3
    dw _default_16x16_4
    dw _default_16x16_5
    dw _default_16x16_6
    dw _default_16x16_7
    dw _default_16x16_8
    dw _default_16x16_9
    dw _default_16x16_colon
    dw _default_16x16_semicolon
    dw _default_16x16_lt
    dw _default_16x16_eq
    dw _default_16x16_gt
    dw _default_16x16_question
    dw _default_16x16_at
    dw _default_16x16_A
    dw _default_16x16_B
    dw _default_16x16_C
    dw _default_16x16_D
    dw _default_16x16_E
    dw _default_16x16_F
    dw _default_16x16_G
    dw _default_16x16_H
    dw _default_16x16_I
    dw _default_16x16_J
    dw _default_16x16_K
    dw _default_16x16_L
    dw _default_16x16_M
    dw _default_16x16_N
    dw _default_16x16_O
    dw _default_16x16_P
    dw _default_16x16_Q
    dw _default_16x16_R
    dw _default_16x16_S
    dw _default_16x16_T
    dw _default_16x16_U
    dw _default_16x16_V
    dw _default_16x16_W
    dw _default_16x16_X
    dw _default_16x16_Y
    dw _default_16x16_Z
    dw _default_16x16_lbracket
    dw _default_16x16_backslash
    dw _default_16x16_rbracket
    dw _default_16x16_caret
    dw _default_16x16_underscore
    dw _default_16x16_backtick
    dw _default_16x16_a
    dw _default_16x16_b
    dw _default_16x16_c
    dw _default_16x16_d
    dw _default_16x16_e
    dw _default_16x16_f
    dw _default_16x16_g
    dw _default_16x16_h
    dw _default_16x16_i
    dw _default_16x16_j
    dw _default_16x16_k
    dw _default_16x16_l
    dw _default_16x16_m
    dw _default_16x16_n
    dw _default_16x16_o
    dw _default_16x16_p
    dw _default_16x16_q
    dw _default_16x16_r
    dw _default_16x16_s
    dw _default_16x16_t
    dw _default_16x16_u
    dw _default_16x16_v
    dw _default_16x16_w
    dw _default_16x16_x
    dw _default_16x16_y
    dw _default_16x16_z
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown
    dw _default_16x16_unknown

; 16x16 Glyphs

_default_16x16_blank:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

; digits
_default_16x16_0:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,000,000,000,000,255,255,255,255,255,255,000,000
    db 000,255,255,255,000,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_1:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_2:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_3:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_4:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,000,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,255,255,255,000,000,000,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_5:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_6:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_7:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_8:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_9:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

; uppercase letters
_default_16x16_A:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_B:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_C:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_D:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_E:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_F:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_G:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_H:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_I:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_J:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_K:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,255,255,255,255,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,255,255,255,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_L:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_M:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,000,000,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_N:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_O:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_P:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_Q:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000

_default_16x16_R:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,255,255,255,255,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,255,255,255,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_S:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_T:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_U:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_V:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_W:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_X:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_Y:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_Z:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

; --- lowercase -----------------------------------------------------
_default_16x16_a:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_b:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_c:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_d:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_e:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_f:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_g:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_h:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_i:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_j:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_k:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,000,000,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,255,255,255,255,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_l:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_m:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_n:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_o:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_p:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_q:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_r:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_s:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_t:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_u:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_v:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_w:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_x:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_y:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_z:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

; other symbols

_default_16x16_exclam:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_dquote:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_hash:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,000,000,255,255,000,000,000,000,000
    db 000,000,000,000,000,255,255,000,000,255,255,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_dollar:
    db 000,000,000,000,000,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,000,255,255,000,000,255,255,255,000,000,000
    db 000,000,255,255,255,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,000,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,255,255,000,000,255,255,255,000,000,000
    db 000,000,255,255,255,000,255,255,000,000,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_percent:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,000,000,000,000,000,255,255,255,000,000,000
    db 000,255,255,000,255,255,000,000,000,255,255,000,255,255,000,000
    db 000,255,255,000,255,255,000,000,255,255,000,000,255,255,000,000
    db 000,000,255,255,255,000,000,255,255,000,000,000,255,255,000,000
    db 000,000,000,000,000,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,000,000,000,255,255,255,000,000,000,000,000
    db 000,000,255,255,000,000,000,255,255,000,255,255,000,000,000,000
    db 000,255,255,000,000,000,000,255,255,000,255,255,000,000,000,000
    db 000,255,255,255,000,000,000,000,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_amp:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,000,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,000,000,000,255,255,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,000,255,255,000,000,255,255,255,000,000,000
    db 000,255,255,255,000,000,000,255,255,000,255,255,255,000,000,000
    db 000,255,255,255,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,255,255,255,000,000,000,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,000,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_squote:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_lparen:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_rparen:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_star:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,255,255,000,000,000,255,255,000,000,000,255,255,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,255,255,000,000,000,255,255,000,000,000,255,255,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_plus:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_comma:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_minus:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_period:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_slash:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_colon:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_semicolon:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_lt:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_eq:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_gt:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_question:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_at:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,255,255,255,255,255,255,255,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_lbracket:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_backslash:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,255,255,255,255,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,255,255,255,255,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,255,255,255,255,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,255,255,255,255
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_rbracket:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,000,000,000,000,000,000,255,255,255,255,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_caret:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,255,255,255,255,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,255,255,255,255,255,255,255,255,000,000,000,000,000
    db 000,000,255,255,255,255,000,000,255,255,255,255,000,000,000,000
    db 000,255,255,255,255,000,000,000,000,000,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_underscore:
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,255,255,255,255,255,255,255,255,255,255,255,255,255,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

_default_16x16_backtick:
    db 000,000,000,255,255,255,255,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,255,255,255,255,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,255,255,255,255,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000
    db 000,000,000,000,000,000,000,000,000,000,000,000,000,000,000,000

; Unknown
_default_16x16_unknown:
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,255,000
    db 000,255,255,000,000,000,000,000,000,000,000,000,000,000,255,255
    db 000,255,000,000,000,255,255,255,255,255,000,000,000,000,000,255
    db 000,255,000,000,255,255,255,255,255,255,255,000,000,000,000,255
    db 000,255,000,255,255,255,000,000,000,255,255,255,000,000,000,255
    db 000,255,000,255,255,255,000,000,000,255,255,255,000,000,000,255
    db 000,255,000,000,000,000,000,000,255,255,255,255,000,000,000,255
    db 000,255,000,000,000,000,000,255,255,255,255,000,000,000,000,255
    db 000,255,000,000,000,000,255,255,255,255,000,000,000,000,000,255
    db 000,255,000,000,000,255,255,255,255,000,000,000,000,000,000,255
    db 000,255,000,000,000,255,255,255,255,000,000,000,000,000,000,255
    db 000,255,000,000,000,000,000,000,000,000,000,000,000,000,000,255
    db 000,255,000,000,000,255,255,255,255,000,000,000,000,000,000,255
    db 000,255,000,000,000,255,255,255,255,000,000,000,000,000,000,255
    db 000,255,255,000,000,000,000,000,000,000,000,000,000,000,255,255
    db 000,000,000,255,255,255,255,255,255,255,255,255,255,255,255,000
