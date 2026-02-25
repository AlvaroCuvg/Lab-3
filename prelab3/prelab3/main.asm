;====================================================
; CONTADOR BINARIO 4 BITS CON INTERRUPCIONES (PCINT)
; BOTONES EN A0 Y A1 - LEDS EN PB0..PB3
;====================================================

.include "M328PDEF.inc"

.cseg
.org 0x0000
    RJMP INICIO

; Interrupción por cambio en PORTC
.org PCI1addr
    RJMP ISR_BOTONES

;====================================================
; INICIO
;====================================================
INICIO:

    ; Inicializar stack
    LDI R16, LOW(RAMEND)
    OUT SPL, R16
    LDI R16, HIGH(RAMEND)
    OUT SPH, R16

    ; PB0..PB3 como salidas
    LDI R16, 0b00001111
    OUT DDRB, R16

    ; PC0 y PC1 como entradas
    IN   R16, DDRC
    ANDI R16, 0b11111100
    OUT  DDRC, R16

    ; Pull-ups en PC0 y PC1
    IN   R16, PORTC
    ORI  R16, 0b00000011
    OUT  PORTC, R16

    CLR R21
    CLR R22

    ; Guardar estado inicial de los botones
    IN  R23, PINC

    RCALL MOSTRAR_LEDS

    ; Habilitar PCINT para PC0 y PC1
    LDI R16, (1<<PCINT8) | (1<<PCINT9)
    STS PCMSK1, R16

    ; Habilitar grupo de interrupciones del PORTC
    LDI R16, (1<<PCIE1)
    STS PCICR, R16

    SEI

;====================================================
; PROGRAMA PRINCIPAL
;====================================================
PRINCIPAL:

    ; Revisar bandera de subir
    SBRS R22, 0
    RJMP REVISAR_BAJAR

    CBR  R22, (1<<0)

    INC  R21
    ANDI R21, 0x0F
    RCALL MOSTRAR_LEDS

REVISAR_BAJAR:

    ; Revisar bandera de bajar
    SBRS R22, 1
    RJMP PRINCIPAL

    CBR  R22, (1<<1)

    DEC  R21
    ANDI R21, 0x0F
    RCALL MOSTRAR_LEDS

    RJMP PRINCIPAL

;====================================================
; ISR DE LOS BOTONES
;====================================================
ISR_BOTONES:

    IN   R16, PINC

    MOV  R17, R16
    EOR  R17, R23

    MOV  R23, R16

    ; Cambio en PC0, subir
    SBRS R17, 0
    RJMP REVISAR_PC1_ISR

    SBRC R16, 0
    RJMP REVISAR_PC1_ISR

    SBR  R22, (1<<0)

REVISAR_PC1_ISR:

    ; Cambio en PC1 , bajar
    SBRS R17, 1
    RJMP SALIR_ISR

    SBRC R16, 1
    RJMP SALIR_ISR

    SBR  R22, (1<<1)

SALIR_ISR:
    RETI

;====================================================
; MOSTRAR CONTADOR EN LOS LEDS
;====================================================
MOSTRAR_LEDS:

    IN   R16, PORTB
    ANDI R16, 0b11110000
    OR   R16, R21
    OUT  PORTB, R16

    RET
