package com.zangar.homeservices.orderchat.application.pro;

import com.zangar.homeservices.orderchat.application.ChatViews.Chat;
import com.zangar.homeservices.orderchat.application.ChatViews.NewMessage;
import com.zangar.homeservices.orderchat.application.ChatViews.Posted;
import com.zangar.homeservices.orderchat.application.ChatViews.Receipts;
import com.zangar.homeservices.orderchat.application.OrderChats;
import com.zangar.homeservices.orderchat.infrastructure.OrderChatRepository;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Only the specialist currently assigned to the order; anyone else learns nothing, not even that the order exists. */
@Service
public class ProOrderChatService {
    private final SpecialistAccess specialists;
    private final OrderChatRepository orders;
    private final OrderChats chats;

    ProOrderChatService(SpecialistAccess specialists, OrderChatRepository orders, OrderChats chats) {
        this.specialists = specialists;
        this.orders = orders;
        this.chats = chats;
    }

    @Transactional(readOnly = true)
    public Chat chat(String subject, UUID bookingId, OrderChats.PageRequest page) {
        return chats.specialistChat(bookingId, requireMine(subject, bookingId), subject, page);
    }

    @Transactional
    public Posted post(String subject, UUID bookingId, NewMessage message) {
        requireMine(subject, bookingId);
        var posted = chats.post(bookingId, subject, OrderChats.SPECIALIST, message);
        // The order row is locked by now: a reassignment that won the race must not leave the old specialist writing.
        requireMine(subject, bookingId);
        return posted;
    }

    @Transactional
    public void receipts(String subject, UUID bookingId, Receipts receipts) {
        UUID specialist = specialists.specialist(subject);
        // Locked, so a reassignment cannot slip between the check and the write.
        if (!orders.lockedOrder(bookingId).map(o -> specialist.equals(o.specialistId())).orElse(false)) throw OrderChats.notFound();
        chats.receipts(bookingId, specialist, subject, OrderChats.SPECIALIST, receipts);
    }

    private UUID requireMine(String subject, UUID bookingId) {
        UUID specialist = specialists.specialist(subject);
        if (!orders.order(bookingId).map(o -> specialist.equals(o.specialistId())).orElse(false)) throw OrderChats.notFound();
        return specialist;
    }
}
