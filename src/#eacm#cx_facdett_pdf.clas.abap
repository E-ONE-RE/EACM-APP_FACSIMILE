CLASS /eacm/cx_facdett_pdf DEFINITION
  PUBLIC INHERITING FROM cx_static_check
  FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    METHODS constructor
      IMPORTING
        iv_text  TYPE string
        previous TYPE REF TO cx_root OPTIONAL.
    METHODS if_message~get_text REDEFINITION.
  PRIVATE SECTION.
    DATA mv_text TYPE string.
ENDCLASS.



CLASS /EACM/CX_FACDETT_PDF IMPLEMENTATION.


  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    mv_text = iv_text.
  ENDMETHOD.


  METHOD if_message~get_text.
    result = mv_text.
  ENDMETHOD.
ENDCLASS.
