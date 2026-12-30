package com.zangar.platformcore.identity.application;

import com.zangar.globaldata.Envelope;
import com.zangar.platformcore.identity.domain.Choice;
import com.zangar.platformcore.identity.domain.Fields;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;

/** Records one act of consent or preference and publishes the merged result. */
public class ChoiceChanges {
    private final RecordStore records;
    private final ChoiceStore choices;
    private final ErasureStore erasures;
    private final Projector projector;

    public ChoiceChanges(RecordStore records, ChoiceStore choices, ErasureStore erasures, Projector projector) {
        this.records = records;
        this.choices = choices;
        this.erasures = erasures;
        this.projector = projector;
    }

    public void apply(Choice.Kind kind, Envelope event) {
        records.lock();
        Fields.require(!event.deleted());
        Choice choice = Choice.parse(kind, event.payload(), event.occurredAt());
        if (erasures.erased(choice.subject())) {
            return;
        }
        choices.append(event.source(), choice, event.occurredAt());
        projector.account(choice.subject());
    }
}
