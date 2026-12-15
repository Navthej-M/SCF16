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
%define SFC16_MinorVersion 2
%define SFC16_PatchVersion 1

;
; macros
;

%define __FRAMEBUFFER__ 0xA000
%define __BACKBUFFER__  0x2000

%define SCF_SCREEN_WIDTH 320
%define SCF_SCREEN_HEIGHT 200
%define SCF_MAX_PIXELS  (SCF_SCREEN_WIDTH * SCF_SCREEN_HEIGHT)

; 8 bit colors from 0x00 to 0xFF

; 0x00..0x0F — standard 16 CGA/EGA colors
%define SCF_COLOR_BLACK           0x00
%define SCF_COLOR_BLUE            0x01
%define SCF_COLOR_GREEN           0x02
%define SCF_COLOR_CYAN            0x03
%define SCF_COLOR_RED             0x04
%define SCF_COLOR_MAGENTA         0x05
%define SCF_COLOR_BROWN           0x06
%define SCF_COLOR_LIGHT_GRAY      0x07
%define SCF_COLOR_DARK_GRAY       0x08
%define SCF_COLOR_LIGHT_BLUE      0x09
%define SCF_COLOR_LIGHT_GREEN     0x0A
%define SCF_COLOR_LIGHT_CYAN      0x0B
%define SCF_COLOR_LIGHT_RED       0x0C
%define SCF_COLOR_LIGHT_MAGENTA   0x0D
%define SCF_COLOR_YELLOW          0x0E
%define SCF_COLOR_WHITE           0x0F

; 0x10..0x1F — 16-step grayscale ramp (0x10 = black -> 0x1F = white)
%define SCF_COLOR_GRAY_0          0x10
%define SCF_COLOR_GRAY_1          0x11
%define SCF_COLOR_GRAY_2          0x12
%define SCF_COLOR_GRAY_3          0x13
%define SCF_COLOR_GRAY_4          0x14
%define SCF_COLOR_GRAY_5          0x15
%define SCF_COLOR_GRAY_6          0x16
%define SCF_COLOR_GRAY_7          0x17
%define SCF_COLOR_GRAY_8          0x18
%define SCF_COLOR_GRAY_9          0x19
%define SCF_COLOR_GRAY_10         0x1A
%define SCF_COLOR_GRAY_11         0x1B
%define SCF_COLOR_GRAY_12         0x1C
%define SCF_COLOR_GRAY_13         0x1D
%define SCF_COLOR_GRAY_14         0x1E
%define SCF_COLOR_GRAY_15         0x1F

; 0x20..0x37 — high brightness, full saturation (vibrant)
%define SCF_COLOR_BLUE_0          0x20
%define SCF_COLOR_INDIGO_0        0x21
%define SCF_COLOR_VIOLET_0        0x22
%define SCF_COLOR_PURPLE_0        0x23
%define SCF_COLOR_MAGENTA_0       0x24
%define SCF_COLOR_CRIMSON_0       0x25
%define SCF_COLOR_RED_0           0x26
%define SCF_COLOR_SCARLET_0       0x27
%define SCF_COLOR_ORANGE_RED_0    0x28
%define SCF_COLOR_ORANGE_0        0x29
%define SCF_COLOR_AMBER_0         0x2A
%define SCF_COLOR_GOLD_0          0x2B
%define SCF_COLOR_YELLOW_0        0x2C
%define SCF_COLOR_CHARTREUSE_0    0x2D
%define SCF_COLOR_LIME_0          0x2E
%define SCF_COLOR_GREEN_0         0x2F
%define SCF_COLOR_EMERALD_0       0x30
%define SCF_COLOR_SPRING_0        0x31
%define SCF_COLOR_MINT_0          0x32
%define SCF_COLOR_TURQUOISE_0     0x33
%define SCF_COLOR_CYAN_0          0x34
%define SCF_COLOR_SKY_0           0x35
%define SCF_COLOR_AZURE_0         0x36
%define SCF_COLOR_COBALT_0        0x37

; 0x38..0x4F — high brightness, medium saturation (soft)
%define SCF_COLOR_BLUE_1          0x38
%define SCF_COLOR_INDIGO_1        0x39
%define SCF_COLOR_VIOLET_1        0x3A
%define SCF_COLOR_PURPLE_1        0x3B
%define SCF_COLOR_MAGENTA_1       0x3C
%define SCF_COLOR_CRIMSON_1       0x3D
%define SCF_COLOR_RED_1           0x3E
%define SCF_COLOR_SCARLET_1       0x3F
%define SCF_COLOR_ORANGE_RED_1    0x40
%define SCF_COLOR_ORANGE_1        0x41
%define SCF_COLOR_AMBER_1         0x42
%define SCF_COLOR_GOLD_1          0x43
%define SCF_COLOR_YELLOW_1        0x44
%define SCF_COLOR_CHARTREUSE_1    0x45
%define SCF_COLOR_LIME_1          0x46
%define SCF_COLOR_GREEN_1         0x47
%define SCF_COLOR_EMERALD_1       0x48
%define SCF_COLOR_SPRING_1        0x49
%define SCF_COLOR_MINT_1          0x4A
%define SCF_COLOR_TURQUOISE_1     0x4B
%define SCF_COLOR_CYAN_1          0x4C
%define SCF_COLOR_SKY_1           0x4D
%define SCF_COLOR_AZURE_1         0x4E
%define SCF_COLOR_COBALT_1        0x4F

; 0x50..0x67 — high brightness, low saturation (pastel)
%define SCF_COLOR_BLUE_2          0x50
%define SCF_COLOR_INDIGO_2        0x51
%define SCF_COLOR_VIOLET_2        0x52
%define SCF_COLOR_PURPLE_2        0x53
%define SCF_COLOR_MAGENTA_2       0x54
%define SCF_COLOR_CRIMSON_2       0x55
%define SCF_COLOR_RED_2           0x56
%define SCF_COLOR_SCARLET_2       0x57
%define SCF_COLOR_ORANGE_RED_2    0x58
%define SCF_COLOR_ORANGE_2        0x59
%define SCF_COLOR_AMBER_2         0x5A
%define SCF_COLOR_GOLD_2          0x5B
%define SCF_COLOR_YELLOW_2        0x5C
%define SCF_COLOR_CHARTREUSE_2    0x5D
%define SCF_COLOR_LIME_2          0x5E
%define SCF_COLOR_GREEN_2         0x5F
%define SCF_COLOR_EMERALD_2       0x60
%define SCF_COLOR_SPRING_2        0x61
%define SCF_COLOR_MINT_2          0x62
%define SCF_COLOR_TURQUOISE_2     0x63
%define SCF_COLOR_CYAN_2          0x64
%define SCF_COLOR_SKY_2           0x65
%define SCF_COLOR_AZURE_2         0x66
%define SCF_COLOR_COBALT_2        0x67

; 0x68..0x7F — medium brightness, full saturation (bright)
%define SCF_COLOR_BLUE_3          0x68
%define SCF_COLOR_INDIGO_3        0x69
%define SCF_COLOR_VIOLET_3        0x6A
%define SCF_COLOR_PURPLE_3        0x6B
%define SCF_COLOR_MAGENTA_3       0x6C
%define SCF_COLOR_CRIMSON_3       0x6D
%define SCF_COLOR_RED_3           0x6E
%define SCF_COLOR_SCARLET_3       0x6F
%define SCF_COLOR_ORANGE_RED_3    0x70
%define SCF_COLOR_ORANGE_3        0x71
%define SCF_COLOR_AMBER_3         0x72
%define SCF_COLOR_GOLD_3          0x73
%define SCF_COLOR_YELLOW_3        0x74
%define SCF_COLOR_CHARTREUSE_3    0x75
%define SCF_COLOR_LIME_3          0x76
%define SCF_COLOR_GREEN_3         0x77
%define SCF_COLOR_EMERALD_3       0x78
%define SCF_COLOR_SPRING_3        0x79
%define SCF_COLOR_MINT_3          0x7A
%define SCF_COLOR_TURQUOISE_3     0x7B
%define SCF_COLOR_CYAN_3          0x7C
%define SCF_COLOR_SKY_3           0x7D
%define SCF_COLOR_AZURE_3         0x7E
%define SCF_COLOR_COBALT_3        0x7F

; 0x80..0x97 — medium brightness, medium saturation (muted)
%define SCF_COLOR_BLUE_4          0x80
%define SCF_COLOR_INDIGO_4        0x81
%define SCF_COLOR_VIOLET_4        0x82
%define SCF_COLOR_PURPLE_4        0x83
%define SCF_COLOR_MAGENTA_4       0x84
%define SCF_COLOR_CRIMSON_4       0x85
%define SCF_COLOR_RED_4           0x86
%define SCF_COLOR_SCARLET_4       0x87
%define SCF_COLOR_ORANGE_RED_4    0x88
%define SCF_COLOR_ORANGE_4        0x89
%define SCF_COLOR_AMBER_4         0x8A
%define SCF_COLOR_GOLD_4          0x8B
%define SCF_COLOR_YELLOW_4        0x8C
%define SCF_COLOR_CHARTREUSE_4    0x8D
%define SCF_COLOR_LIME_4          0x8E
%define SCF_COLOR_GREEN_4         0x8F
%define SCF_COLOR_EMERALD_4       0x90
%define SCF_COLOR_SPRING_4        0x91
%define SCF_COLOR_MINT_4          0x92
%define SCF_COLOR_TURQUOISE_4     0x93
%define SCF_COLOR_CYAN_4          0x94
%define SCF_COLOR_SKY_4           0x95
%define SCF_COLOR_AZURE_4         0x96
%define SCF_COLOR_COBALT_4        0x97

; 0x98..0xAF — medium brightness, low saturation (dusty)
%define SCF_COLOR_BLUE_5          0x98
%define SCF_COLOR_INDIGO_5        0x99
%define SCF_COLOR_VIOLET_5        0x9A
%define SCF_COLOR_PURPLE_5        0x9B
%define SCF_COLOR_MAGENTA_5       0x9C
%define SCF_COLOR_CRIMSON_5       0x9D
%define SCF_COLOR_RED_5           0x9E
%define SCF_COLOR_SCARLET_5       0x9F
%define SCF_COLOR_ORANGE_RED_5    0xA0
%define SCF_COLOR_ORANGE_5        0xA1
%define SCF_COLOR_AMBER_5         0xA2
%define SCF_COLOR_GOLD_5          0xA3
%define SCF_COLOR_YELLOW_5        0xA4
%define SCF_COLOR_CHARTREUSE_5    0xA5
%define SCF_COLOR_LIME_5          0xA6
%define SCF_COLOR_GREEN_5         0xA7
%define SCF_COLOR_EMERALD_5       0xA8
%define SCF_COLOR_SPRING_5        0xA9
%define SCF_COLOR_MINT_5          0xAA
%define SCF_COLOR_TURQUOISE_5     0xAB
%define SCF_COLOR_CYAN_5          0xAC
%define SCF_COLOR_SKY_5           0xAD
%define SCF_COLOR_AZURE_5         0xAE
%define SCF_COLOR_COBALT_5        0xAF

; 0xB0..0xC7 — low brightness, full saturation (dark)
%define SCF_COLOR_BLUE_6          0xB0
%define SCF_COLOR_INDIGO_6        0xB1
%define SCF_COLOR_VIOLET_6        0xB2
%define SCF_COLOR_PURPLE_6        0xB3
%define SCF_COLOR_MAGENTA_6       0xB4
%define SCF_COLOR_CRIMSON_6       0xB5
%define SCF_COLOR_RED_6           0xB6
%define SCF_COLOR_SCARLET_6       0xB7
%define SCF_COLOR_ORANGE_RED_6    0xB8
%define SCF_COLOR_ORANGE_6        0xB9
%define SCF_COLOR_AMBER_6         0xBA
%define SCF_COLOR_GOLD_6          0xBB
%define SCF_COLOR_YELLOW_6        0xBC
%define SCF_COLOR_CHARTREUSE_6    0xBD
%define SCF_COLOR_LIME_6          0xBE
%define SCF_COLOR_GREEN_6         0xBF
%define SCF_COLOR_EMERALD_6       0xC0
%define SCF_COLOR_SPRING_6        0xC1
%define SCF_COLOR_MINT_6          0xC2
%define SCF_COLOR_TURQUOISE_6     0xC3
%define SCF_COLOR_CYAN_6          0xC4
%define SCF_COLOR_SKY_6           0xC5
%define SCF_COLOR_AZURE_6         0xC6
%define SCF_COLOR_COBALT_6        0xC7

; 0xC8..0xDF — low brightness, medium saturation (very dark)
%define SCF_COLOR_BLUE_7          0xC8
%define SCF_COLOR_INDIGO_7        0xC9
%define SCF_COLOR_VIOLET_7        0xCA
%define SCF_COLOR_PURPLE_7        0xCB
%define SCF_COLOR_MAGENTA_7       0xCC
%define SCF_COLOR_CRIMSON_7       0xCD
%define SCF_COLOR_RED_7           0xCE
%define SCF_COLOR_SCARLET_7       0xCF
%define SCF_COLOR_ORANGE_RED_7    0xD0
%define SCF_COLOR_ORANGE_7        0xD1
%define SCF_COLOR_AMBER_7         0xD2
%define SCF_COLOR_GOLD_7          0xD3
%define SCF_COLOR_YELLOW_7        0xD4
%define SCF_COLOR_CHARTREUSE_7    0xD5
%define SCF_COLOR_LIME_7          0xD6
%define SCF_COLOR_GREEN_7         0xD7
%define SCF_COLOR_EMERALD_7       0xD8
%define SCF_COLOR_SPRING_7        0xD9
%define SCF_COLOR_MINT_7          0xDA
%define SCF_COLOR_TURQUOISE_7     0xDB
%define SCF_COLOR_CYAN_7          0xDC
%define SCF_COLOR_SKY_7           0xDD
%define SCF_COLOR_AZURE_7         0xDE
%define SCF_COLOR_COBALT_7        0xDF

; 0xE0..0xF7 — low brightness, low saturation (dim)
%define SCF_COLOR_BLUE_8          0xE0
%define SCF_COLOR_INDIGO_8        0xE1
%define SCF_COLOR_VIOLET_8        0xE2
%define SCF_COLOR_PURPLE_8        0xE3
%define SCF_COLOR_MAGENTA_8       0xE4
%define SCF_COLOR_CRIMSON_8       0xE5
%define SCF_COLOR_RED_8           0xE6
%define SCF_COLOR_SCARLET_8       0xE7
%define SCF_COLOR_ORANGE_RED_8    0xE8
%define SCF_COLOR_ORANGE_8        0xE9
%define SCF_COLOR_AMBER_8         0xEA
%define SCF_COLOR_GOLD_8          0xEB
%define SCF_COLOR_YELLOW_8        0xEC
%define SCF_COLOR_CHARTREUSE_8    0xED
%define SCF_COLOR_LIME_8          0xEE
%define SCF_COLOR_GREEN_8         0xEF
%define SCF_COLOR_EMERALD_8       0xF0
%define SCF_COLOR_SPRING_8        0xF1
%define SCF_COLOR_MINT_8          0xF2
%define SCF_COLOR_TURQUOISE_8     0xF3
%define SCF_COLOR_CYAN_8          0xF4
%define SCF_COLOR_SKY_8           0xF5
%define SCF_COLOR_AZURE_8         0xF6
%define SCF_COLOR_COBALT_8        0xF7

; 0xF8..0xFF — pure neutrals (black -> white, no hue)
%define SCF_COLOR_NEUTRAL_BLACK   0xF8
%define SCF_COLOR_NEUTRAL_DARKEST 0xF9
%define SCF_COLOR_NEUTRAL_DARK    0xFA
%define SCF_COLOR_NEUTRAL_DIM     0xFB
%define SCF_COLOR_NEUTRAL_MID     0xFC
%define SCF_COLOR_NEUTRAL_LIGHT   0xFD
%define SCF_COLOR_NEUTRAL_BRIGHT  0xFE
%define SCF_COLOR_NEUTRAL_WHITE   0xFF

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
