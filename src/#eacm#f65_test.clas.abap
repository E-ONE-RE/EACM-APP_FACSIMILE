CLASS /eacm/f65_test DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS /eacm/f65_test IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.

    DATA(lo_f65) = NEW   /eacm/f65_job( ).
*    lo_f65->run_manual( iv_facsimile_id = '1821' iv_competence = '202612'). "rettifica
*    lo_f65->run_manual( iv_facsimile_id = '1822' iv_competence = '202612'). "anticipo
    lo_f65->run_manual( iv_facsimile_id = '1823' iv_competence = '202612' ). "recupero anticipo

    DATA(lt_log) = lo_f65->get_log( ).
    out->write( lt_log ).

  ENDMETHOD.
ENDCLASS.
