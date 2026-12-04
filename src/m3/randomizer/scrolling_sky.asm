; ============================================================================
; Scrolling-sky fallback
; ============================================================================

!SKY_STATE     = $7E1F6A    ; 0 clean / 1 tracking / 2 exact match / 3 flushed
!SKY_BEST_DIST = $7E1F6C    ; best |entry screen Y - arrival screen Y| so far
!SKY_BEST_Y    = $7E1F6E    ; interpreter Y offset of the best entry

; --- Immediate-DMA interpreter: $000E handler body ($82E9D5+14 points here)
org $82E9E7
    jsl SkyDoorCommand
    bcs +
    clc
    rts
+   jmp $E9F7                   ; INY : INY : fall into the $0002 copy body
warnpc $82E9F7

; --- Transfer-queue interpreter: $000E handler body ($82E5C7+14 points here)
org $82E5D9
    jsl SkyDoorCommand
    bcs +
    clc
    rts
+   jmp $E5E9                   ; INY : INY : fall into the $0002 queue body
warnpc $82E5E9

; --- Repoint both list terminators (command $0000) to the fallback stubs
org $82E9D5
    dw SkyEndStubImmediate&$FFFF
org $82E5C7
    dw SkyEndStubQueued&$FFFF

; Tail of the bank $82 free block claimed in patches.asm ($82F7D0-$82F7FF;
; handle_door_transition uses the first bytes)
org $82F7E0
SkyEndStubImmediate:
    jsl SkyEndCommand
    bcs +
    sec
    rts
+   jmp $E9F7
SkyEndStubQueued:
    jsl SkyEndCommand
    bcs +
    sec
    rts
+   jmp $E5E9
warnpc $82F800

org $8FF300

; Replaces the vanilla $000E "copy if door matches" test.
; In: DB = $8F, 16-bit A/X/Y, Y -> this entry's door-pointer word.
; Out: carry set = execute this entry's copy (caller does INY:INY + copy),
;      carry clear = entry skipped, Y advanced past its 9 remaining bytes.
SkyDoorCommand:
    lda $0000,y                 ; Entry's door pointer
    cmp $078D                   ; Door we arrived through
    bne .no_match
    lda #$0002
    sta.l !SKY_STATE            ; Exact match: suppress the fallback this run
    sec
    rtl

.no_match
    lda.l !SKY_STATE
    cmp #$0002
    beq .advance                ; A previous entry matched: nothing to track
    cmp #$0000
    bne +
    lda #$FFFF                  ; First unmatched entry this run:
    sta.l !SKY_BEST_DIST        ; initialize the candidate tracking
    lda #$0001
    sta.l !SKY_STATE
+
    lda $0000,y                 ; Distance = |entry screen Y - ours| (both <<8)
    tax
    lda.l $830006,x             ; Door record bytes 6/7 = dest screen X/Y
    and #$FF00
    pha
    ldx $078D
    lda.l $830006,x
    and #$FF00
    sec
    sbc $01,s
    bcs +
    eor #$FFFF                  ; Absolute value
    inc
+   plx                         ; Drop the saved entry Y
    cmp.l !SKY_BEST_DIST
    bcs .advance
    sta.l !SKY_BEST_DIST
    tya
    sta.l !SKY_BEST_Y           ; Remember the closest entry so far

.advance
    tya
    clc
    adc #$0009
    tay
    clc
    rtl

SkyEndCommand:
    lda.l !SKY_STATE
    cmp #$0001
    beq .flush
    lda #$0000
    sta.l !SKY_STATE
    clc
    rtl

.flush
    lda #$0003
    sta.l !SKY_STATE
    lda.l !SKY_BEST_Y
    tay
    sec
    rtl
warnpc $8FF400
