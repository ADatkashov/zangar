package com.zangar.homeservices.orderchat.application.client;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.orderchat.application.ChatViews.Chat;
import com.zangar.homeservices.orderchat.application.ChatViews.NewMessage;
import com.zangar.homeservices.orderchat.application.ChatViews.Posted;
import com.zangar.homeservices.orderchat.application.ChatViews.Receipts;
import com.zangar.homeservices.orderchat.application.OrderChats;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ClientOrderChatService {
    private final BookingAccess bookings;
    private final OrderChats chats;

    ClientOrderChatService(BookingAccess bookings, OrderChats chats) {
        this.bookings = bookings;
        this.chats = chats;
    }

    @Transactional(readOnly = true)
    public Chat chat(String consumer, UUID bookingId, OrderChats.PageRequest page) {
        bookings.consumerBooking(consumer, bookingId);
        return chats.clientChat(bookingId, consumer, page);
    }

    @Transactional
    public Posted post(String consumer, UUID bookingId, NewMessage message) {
        bookings.consumerBooking(consumer, bookingId);
        return chats.post(bookingId, consumer, OrderChats.CONSUMER, message);
    }

    @Transactional
    public void receipts(String consumer, UUID bookingId, Receipts receipts) {
        bookings.consumerBooking(consumer, bookingId);
        chats.receipts(bookingId, null, consumer, OrderChats.CONSUMER, receipts);
    }
}
