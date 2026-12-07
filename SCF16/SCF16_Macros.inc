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

%ifndef SCF16_MACROS_INC
%define SCF16_MACROS_INC

%define SFC16_MajorVersion 1
%define SFC16_MinorVersion 0
%define SFC16_PatchVersion 0

;
; macros
;

%define FRAMEBUFFER 0xA000
%define BACKBUFFER  0x2000

%define SCREEN_WIDTH 320
%define SCREEN_HEIGHT 200
%define MAX_PIXELS  (SCREEN_WIDTH * SCREEN_HEIGHT)

; special dedicated registors (NEVER USE 'em DIRECTLT)
%define CANVAS_SEG es ; cuz it's always either poining to fb (rendering) or bb
                      ; (mainloop)

; 16 bit colors
%define SCF_COLOR_BLACK             0x00
%define SCF_COLOR_BLUE              0x01
%define SCF_COLOR_GREEN             0x02
%define SCF_COLOR_CYAN              0x03
%define SCF_COLOR_RED               0x04
%define SCF_COLOR_MAGENTA           0x05
%define SCF_COLOR_BROWN             0x06
%define SCF_COLOR_LIGHT_GRAY        0x07
%define SCF_COLOR_DARK_GRAY         0x08
%define SCF_COLOR_LIGHT_BLUE        0x09
%define SCF_COLOR_LIGHT_GREEN       0x0A
%define SCF_COLOR_LIGHT_CYAN        0x0B
%define SCF_COLOR_LIGHT_RED         0x0C
%define SCF_COLOR_LIGHT_MAGENTA     0x0D
%define SCF_COLOR_YELLOW            0x0E
%define SCF_COLOR_WHITE             0x0F

; errors (I put them like tree on purpose for... easy identification ig)
%define ERROR_IN_PIXEL_INDEX                                -1
    %define PIXEL_INDEX_ERROR_X_LESSER_THAN_0                  0
    %define PIXEL_INDEX_ERROR_X_GREATER_OR_EQUALS_DISPLAY_X    1
    %define PIXEL_INDEX_ERROR_Y_LESSER_THAN_0                  2
    %define PIXEL_INDEX_ERROR_Y_GREATER_OR_EQUALS_DISPLAY_Y    3

;
; STRUCs
;

; the struct for a Rect
struc SCF_Rect
    .x: resw 1 ; x position
    .y: resw 1 ; y position
    .w: resw 1 ; width
    .h: resw 1 ; height
endstruc

; the struct for the animation player
struc SCF_Animation
    .change_frame: resw 1 ; change to next sprite every `.change_frame` frames.
                          ; NOTE The _frame_count should be >= this one. Use
                          ; `set_frame_count_reset_limit`
    .total_frames: resw 1 ; total frames in the animation
    .frames_org: resw 1   ; the starting address of head of frames
    .playing: resb 1      ; true means animation should play, and vice versa

    ; private (SHOULD SET ALL to 0)

    ._last_frame_index: resw 1 ; the last frame index to not to always play
                               ; first frame
endstruc

; sttruc for font
struc SCF_Font
    ; size
    .w: resw 1 ; width of the font
    .h: resw 1 ; height of the font

    ; pointer to the table (table should start from ASCII 0)
    .font_table: resw 1
endstruc

%endif
