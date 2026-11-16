CLASS /eacm/cl_fac_generate_job DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    INTERFACES if_apj_rt_run.

    DATA p_zamcf TYPE /eacm/zamcf.
    DATA p_bldat TYPE bldat.
    DATA p_bukrs TYPE bukrs.
    DATA p_vkorg TYPE vkorg.
    DATA p_vtweg TYPE vtweg.
    DATA p_zclpr TYPE /eacm/zclpr.
    DATA p_zcdaz TYPE /eacm/zcdaz.

  PRIVATE SECTION.

    METHODS build_ranges
      RETURNING
        VALUE(rt_ranges)
          TYPE if_rap_query_filter=>tt_name_range_pairs.

    METHODS release_lock
      IMPORTING
        io_lock TYPE REF TO if_abap_lock_object.

ENDCLASS.



CLASS /EACM/CL_FAC_GENERATE_JOB IMPLEMENTATION.


  METHOD build_ranges.

    APPEND VALUE #(
      name  = 'ZAMCF'
      range = VALUE #(
        ( sign   = 'I'
          option = 'EQ'
          low    = p_zamcf )
      )
    ) TO rt_ranges.

    DATA(lv_bldat) = COND bldat(
      WHEN p_bldat IS INITIAL
        THEN cl_abap_context_info=>get_system_date( )
      ELSE p_bldat
    ).

    APPEND VALUE #(
      name  = 'BLDAT'
      range = VALUE #(
        ( sign   = 'I'
          option = 'EQ'
          low    = lv_bldat )
      )
    ) TO rt_ranges.

    IF p_bukrs IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'BUKRS'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_bukrs )
        )
      ) TO rt_ranges.
    ENDIF.

    IF p_vkorg IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'VKORG'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_vkorg )
        )
      ) TO rt_ranges.
    ENDIF.

    IF p_vtweg IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'VTWEG'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_vtweg )
        )
      ) TO rt_ranges.
    ENDIF.

    IF p_zclpr IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'ZCLPR'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_zclpr )
        )
      ) TO rt_ranges.
    ENDIF.

    IF p_zcdaz IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'ZCDAZ'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_zcdaz )
        )
      ) TO rt_ranges.
    ENDIF.

  ENDMETHOD.


  METHOD release_lock.

    IF io_lock IS NOT BOUND.
      RETURN.
    ENDIF.

    TRY.
        io_lock->dequeue( ).
      CATCH cx_abap_lock_failure INTO DATA(lo_failure).
        "Il job sta comunque terminando
        DATA(msg) = lo_failure->get_text( ).
    ENDTRY.

  ENDMETHOD.


  METHOD if_apj_rt_run~execute.

    DATA lv_lock_id TYPE /eacm/facgenlock-lock_id
         VALUE 'FACSIMILE'.

    TRY.
        DATA(lo_lock) =
          cl_abap_lock_object_factory=>get_instance(
            iv_name = '/EACM/E_FACGEN'
          ).

        lo_lock->enqueue(
          it_parameter = VALUE #(
            ( name  = 'LOCK_ID'
              value = REF #( lv_lock_id ) )
          )
        ).

      CATCH cx_abap_foreign_lock INTO DATA(lx_foreign).
        "Il job risulterà fallito e sarà visibile nel monitor
        RAISE SHORTDUMP lx_foreign.

      CATCH cx_abap_lock_failure INTO DATA(lx_lock).
        RAISE SHORTDUMP lx_lock.
    ENDTRY.

    DATA lt_ranges
      TYPE if_rap_query_filter=>tt_name_range_pairs.

    "Obbligatorio
    APPEND VALUE #(
      name  = 'ZAMCF'
      range = VALUE #(
        ( sign = 'I' option = 'EQ' low = p_zamcf )
      )
    ) TO lt_ranges.

    "BLDAT rimane facoltativa: se vuota usa la data odierna
    DATA(lv_bldat) = COND bldat(
      WHEN p_bldat IS INITIAL
        THEN cl_abap_context_info=>get_system_date( )
      ELSE p_bldat
    ).

    APPEND VALUE #(
      name  = 'BLDAT'
      range = VALUE #(
        ( sign = 'I' option = 'EQ' low = lv_bldat )
      )
    ) TO lt_ranges.

    IF p_bukrs IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'BUKRS'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_bukrs )
        )
      ) TO lt_ranges.
    ENDIF.

    IF p_vkorg IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'VKORG'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_vkorg )
        )
      ) TO lt_ranges.
    ENDIF.

    IF p_vtweg IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'VTWEG'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_vtweg )
        )
      ) TO lt_ranges.
    ENDIF.

    IF p_zclpr IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'ZCLPR'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_zclpr )
        )
      ) TO lt_ranges.
    ENDIF.

    IF p_zcdaz IS NOT INITIAL.
      APPEND VALUE #(
        name  = 'ZCDAZ'
        range = VALUE #(
          ( sign = 'I' option = 'EQ' low = p_zcdaz )
        )
      ) TO lt_ranges.
    ENDIF.

    NEW /eacm/cl_facsimile(
      i_ranges = lt_ranges
    )->generate( ).

    TRY.
        lo_lock->dequeue( ).
      CATCH cx_abap_lock_failure INTO lx_lock.
        RAISE SHORTDUMP lx_lock.
    ENDTRY.

  ENDMETHOD.
ENDCLASS.
